using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;
using System.Xml.Linq;
using Microsoft.Win32;

// Giao diện fetch/pull toàn bộ git repo đã bookmark trong SourceTree.
// Pull chỉ fast-forward; repo có thay đổi chưa commit thì bỏ qua.

static class Config
{
    public static readonly string Bookmarks = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        @"Atlassian\SourceTree\bookmarks.xml");
    // Repo không còn trên GitHub, bỏ khỏi danh sách.
    public static readonly HashSet<string> Excluded =
        new HashSet<string>(StringComparer.OrdinalIgnoreCase) { "blazeup-mobile-expense-lib-old" };
    public const int MaxParallel = 8;
    // Folder chứa repo, quét tới 3 cấp (repo clone mới tự xuất hiện).
    public static readonly string Root = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), @"Desktop\Terralogic");
    // Nút 1:1: repo nhóm mobile và các nhánh chính được giữ lại.
    public const string MobilePrefix = "blazeup-mobile-";
    public static readonly string[] MainBranches = { "dev", "dev_new", "production" };
}

static class Git
{
    static readonly string Exe = Find();

    static string Find()
    {
        foreach (var dir in (Environment.GetEnvironmentVariable("PATH") ?? "").Split(';'))
        {
            try
            {
                var p = Path.Combine(dir.Trim().Trim('"'), "git.exe");
                if (File.Exists(p)) return p;
            }
            catch (ArgumentException) { }
        }
        var candidates = new[] {
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), @"Git\cmd\git.exe"),
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), @"Atlassian\SourceTree\git_local\cmd\git.exe"),
        };
        foreach (var c in candidates) if (File.Exists(c)) return c;
        return "git";
    }

    static string Quote(string s)
    {
        if (s.Length > 0 && s.IndexOfAny(new[] { ' ', '\t', '"' }) < 0) return s;
        return "\"" + s.Replace("\"", "\\\"") + "\"";
    }

    public static Tuple<int, string> Run(string dir, params string[] args)
    {
        var psi = new ProcessStartInfo(Exe,
            "-C " + Quote(dir.TrimEnd('\\')) + " " + string.Join(" ", args.Select(Quote)));
        psi.UseShellExecute = false;
        psi.CreateNoWindow = true;
        psi.RedirectStandardOutput = true;
        psi.RedirectStandardError = true;
        psi.StandardOutputEncoding = Encoding.UTF8;
        psi.StandardErrorEncoding = Encoding.UTF8;
        // Không hỏi đăng nhập: 16 repo chạy song song sẽ bật 16 hộp thoại.
        // GCM_GUI_PROMPT=0 chặn hộp thoại nhưng vẫn đọc được token đã lưu;
        // GCM_INTERACTIVE=never thì chặn luôn cả token đã lưu, đừng dùng.
        psi.EnvironmentVariables["GIT_TERMINAL_PROMPT"] = "0";
        psi.EnvironmentVariables["GCM_GUI_PROMPT"] = "0";
        try
        {
            using (var p = Process.Start(psi))
            {
                var err = p.StandardError.ReadToEndAsync();
                var output = p.StandardOutput.ReadToEnd();
                p.WaitForExit();
                return Tuple.Create(p.ExitCode, (output + err.Result).Trim());
            }
        }
        catch (Exception e) { return Tuple.Create(-1, e.Message); }
    }
}

enum Kind { Idle, Working, UpToDate, Behind, Pulled, Dirty, NoUpstream, Error, Synced, Warn }

sealed class RepoState
{
    public readonly Kind Kind;
    public readonly int N;
    public readonly string Message;
    RepoState(Kind k, int n, string m) { Kind = k; N = n; Message = m; }

    public static readonly RepoState Idle = new RepoState(Kind.Idle, 0, null);
    public static readonly RepoState Working = new RepoState(Kind.Working, 0, null);
    public static readonly RepoState UpToDate = new RepoState(Kind.UpToDate, 0, null);
    public static readonly RepoState NoUpstream = new RepoState(Kind.NoUpstream, 0, null);
    public static RepoState Behind(int n) { return new RepoState(Kind.Behind, n, null); }
    public static RepoState Pulled(int n) { return new RepoState(Kind.Pulled, n, null); }
    public static RepoState Dirty(int n) { return new RepoState(Kind.Dirty, n, null); }
    public static RepoState Error(string m) { return new RepoState(Kind.Error, 0, m); }
    public static RepoState Synced(string m) { return new RepoState(Kind.Synced, 0, m); }
    public static RepoState Warn(string m) { return new RepoState(Kind.Warn, 0, m); }

    public string Label
    {
        get
        {
            switch (Kind)
            {
                case Kind.Working: return "Đang chạy…";
                case Kind.UpToDate: return "Mới nhất";
                case Kind.Behind: return "Chờ pull " + N;
                case Kind.Pulled: return "Đã pull " + N;
                case Kind.Dirty: return "Có thay đổi local (chờ " + N + ")";
                case Kind.NoUpstream: return "Không có upstream";
                case Kind.Error: case Kind.Synced: case Kind.Warn: return Message;
                default: return "—";
            }
        }
    }

    public Color Color(Theme t)
    {
        switch (Kind)
        {
            case Kind.UpToDate: case Kind.Pulled: case Kind.Synced: return t.Green;
            case Kind.Behind: return t.Blue;
            case Kind.Dirty: case Kind.NoUpstream: case Kind.Warn: return t.Orange;
            case Kind.Error: return t.Red;
            default: return t.Secondary;
        }
    }
}

sealed class Repo
{
    public string Path;
    public string Name { get { return System.IO.Path.GetFileName(Path.TrimEnd('\\')); } }
    public string Branch = "";
    public RepoState State = RepoState.Idle;
    public Group Group;
}

enum Group { BE, FE, Mobile, Other }

static class Groups
{
    public static readonly Group[] All = { Group.BE, Group.FE, Group.Mobile, Group.Other };
    public static string Title(Group g)
    {
        switch (g) { case Group.BE: return "Backend"; case Group.Mobile: return "Mobile"; case Group.Other: return "Khác"; default: return "Frontend"; }
    }
    // Khác: remote không thuộc org blazeupai; BE: microservice; Mobile: blazeup-mobile-*;
    // còn lại (subapp, hostapp, harness…) vào FE.
    public static Group Of(string name, string remote)
    {
        if (remote.IndexOf("/blazeupai/", StringComparison.OrdinalIgnoreCase) < 0 &&
            remote.IndexOf(":blazeupai/", StringComparison.OrdinalIgnoreCase) < 0) return Group.Other;
        if (name.StartsWith(Config.MobilePrefix)) return Group.Mobile;
        if (name.Contains("microservice") || name.StartsWith("BE_")) return Group.BE;
        return Group.FE;
    }
}

sealed class Theme
{
    public Color Window, ListBg, Text, Secondary, Separator, Green, Blue, Orange, Red, ButtonBg, ButtonBorder;
    public bool Dark;

    public static Theme Current()
    {
        bool dark = false;
        try
        {
            var v = Registry.GetValue(
                @"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize",
                "AppsUseLightTheme", 1);
            dark = v is int && (int)v == 0;
        }
        catch { }
        // Màu hệ thống macOS (light/dark).
        return dark
            ? new Theme {
                Dark = true,
                Window = Color.FromArgb(40, 40, 40), ListBg = Color.FromArgb(30, 30, 30),
                Text = Color.FromArgb(235, 235, 240), Secondary = Color.FromArgb(152, 152, 157),
                Separator = Color.FromArgb(56, 56, 58),
                Green = Color.FromArgb(48, 209, 88), Blue = Color.FromArgb(10, 132, 255),
                Orange = Color.FromArgb(255, 159, 10), Red = Color.FromArgb(255, 69, 58),
                ButtonBg = Color.FromArgb(90, 90, 92), ButtonBorder = Color.FromArgb(90, 90, 92) }
            : new Theme {
                Window = Color.FromArgb(236, 236, 236), ListBg = Color.White,
                Text = Color.FromArgb(29, 29, 31), Secondary = Color.FromArgb(134, 134, 139),
                Separator = Color.FromArgb(229, 229, 234),
                Green = Color.FromArgb(52, 199, 89), Blue = Color.FromArgb(0, 122, 255),
                Orange = Color.FromArgb(255, 149, 0), Red = Color.FromArgb(255, 59, 48),
                ButtonBg = Color.White, ButtonBorder = Color.FromArgb(200, 200, 204) };
    }
}

static class Draw
{
    public static GraphicsPath RoundRect(RectangleF r, float radius)
    {
        var p = new GraphicsPath();
        float d = radius * 2;
        p.AddArc(r.X, r.Y, d, d, 180, 90);
        p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
        p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        p.CloseFigure();
        return p;
    }

    // Vẽ lại các SF Symbol dùng trong bản macOS.
    public static void StateIcon(Graphics g, Kind kind, RectangleF r, Color c)
    {
        g.SmoothingMode = SmoothingMode.AntiAlias;
        float w = r.Width, cx = r.X + w / 2, cy = r.Y + w / 2;
        using (var fill = new SolidBrush(c))
        using (var pen = new Pen(Color.White, w * 0.13f) { StartCap = LineCap.Round, EndCap = LineCap.Round, LineJoin = LineJoin.Round })
        {
            switch (kind)
            {
                case Kind.UpToDate:
                case Kind.Pulled:
                case Kind.Synced:
                    g.FillEllipse(fill, r);
                    g.DrawLines(pen, new[] {
                        new PointF(r.X + w * 0.28f, cy + w * 0.02f),
                        new PointF(r.X + w * 0.44f, cy + w * 0.17f),
                        new PointF(r.X + w * 0.72f, cy - w * 0.15f) });
                    break;
                case Kind.Behind:
                    g.FillEllipse(fill, r);
                    g.DrawLine(pen, cx, r.Y + w * 0.25f, cx, r.Y + w * 0.73f);
                    g.DrawLines(pen, new[] {
                        new PointF(cx - w * 0.2f, r.Y + w * 0.53f),
                        new PointF(cx, r.Y + w * 0.73f),
                        new PointF(cx + w * 0.2f, r.Y + w * 0.53f) });
                    break;
                case Kind.Dirty:
                case Kind.NoUpstream:
                case Kind.Warn:
                    using (var tri = new GraphicsPath())
                    {
                        tri.AddPolygon(new[] {
                            new PointF(cx, r.Y + w * 0.04f),
                            new PointF(r.Right, r.Bottom - w * 0.06f),
                            new PointF(r.X, r.Bottom - w * 0.06f) });
                        using (var outline = new Pen(c, w * 0.12f) { LineJoin = LineJoin.Round })
                            g.DrawPath(outline, tri);
                        g.FillPath(fill, tri);
                    }
                    g.DrawLine(pen, cx, r.Y + w * 0.38f, cx, r.Y + w * 0.62f);
                    using (var dot = new SolidBrush(Color.White))
                        g.FillEllipse(dot, cx - w * 0.07f, r.Y + w * 0.72f, w * 0.14f, w * 0.14f);
                    break;
                case Kind.Error:
                    var pts = new PointF[8];
                    for (int i = 0; i < 8; i++)
                    {
                        double a = Math.PI / 8 + i * Math.PI / 4;
                        pts[i] = new PointF(cx + (float)Math.Cos(a) * w / 2, cy + (float)Math.Sin(a) * w / 2);
                    }
                    g.FillPolygon(fill, pts);
                    float k = w * 0.18f;
                    g.DrawLine(pen, cx - k, cy - k, cx + k, cy + k);
                    g.DrawLine(pen, cx + k, cy - k, cx - k, cy + k);
                    break;
                default:
                    using (var ring = new Pen(c, w * 0.09f))
                        g.DrawEllipse(ring, r.X + w * 0.05f, r.Y + w * 0.05f, w * 0.9f, w * 0.9f);
                    break;
            }
        }
    }
}

sealed class MacButton : Control
{
    public bool Prominent, Destructive;
    public Theme Theme;
    bool hover, down;

    public MacButton()
    {
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer |
                 ControlStyles.UserPaint | ControlStyles.SupportsTransparentBackColor | ControlStyles.ResizeRedraw, true);
        Cursor = Cursors.Default;
    }

    protected override void OnMouseEnter(EventArgs e) { hover = true; Invalidate(); base.OnMouseEnter(e); }
    protected override void OnMouseLeave(EventArgs e) { hover = false; down = false; Invalidate(); base.OnMouseLeave(e); }
    protected override void OnMouseDown(MouseEventArgs e) { down = true; Invalidate(); base.OnMouseDown(e); }
    protected override void OnMouseUp(MouseEventArgs e) { down = false; Invalidate(); base.OnMouseUp(e); }
    protected override void OnEnabledChanged(EventArgs e) { Invalidate(); base.OnEnabledChanged(e); }

    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        g.Clear(Parent != null ? Parent.BackColor : Theme.Window);
        var r = new RectangleF(0.5f, 0.5f, Width - 1.5f, Height - 1.5f);
        Color accent = Destructive ? Theme.Red : Theme.Blue;
        Color bg = Prominent ? accent : Theme.ButtonBg;
        Color fg = Prominent ? Color.White : Theme.Text;
        if (Enabled && down) bg = ControlPaint.Dark(bg, 0.1f);
        else if (Enabled && hover) bg = Prominent ? ControlPaint.Light(bg, 0.15f) : (Theme.Dark ? ControlPaint.Light(bg, 0.2f) : Color.FromArgb(246, 246, 246));
        if (!Enabled)
        {
            bg = Prominent ? Color.FromArgb(Theme.Dark ? 70 : 150, accent) : Color.FromArgb(Theme.Dark ? 80 : 160, Theme.ButtonBg);
            fg = Color.FromArgb(130, fg);
        }
        using (var path = Draw.RoundRect(r, Height * 0.22f))
        {
            using (var b = new SolidBrush(bg)) g.FillPath(b, path);
            if (!Prominent)
                using (var p = new Pen(Theme.ButtonBorder)) g.DrawPath(p, path);
        }
        TextRenderer.DrawText(g, Text, Font, ClientRectangle, fg,
            TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine);
    }
}

sealed class Spinner : Control
{
    public Theme Theme;
    readonly System.Windows.Forms.Timer timer = new System.Windows.Forms.Timer { Interval = 80 };
    int step;

    public Spinner()
    {
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint, true);
        timer.Tick += delegate { step = (step + 1) % 8; Invalidate(); };
    }

    protected override void OnVisibleChanged(EventArgs e)
    {
        timer.Enabled = Visible;
        base.OnVisibleChanged(e);
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics;
        g.Clear(Parent != null ? Parent.BackColor : Theme.Window);
        g.SmoothingMode = SmoothingMode.AntiAlias;
        float c = Width / 2f, rIn = Width * 0.22f, rOut = Width * 0.46f;
        for (int i = 0; i < 8; i++)
        {
            int age = (step - i + 8) % 8;
            int alpha = 255 - age * 28;
            double a = i * Math.PI / 4 - Math.PI / 2;
            using (var p = new Pen(Color.FromArgb(alpha, Theme.Secondary), Width * 0.11f) { StartCap = LineCap.Round, EndCap = LineCap.Round })
                g.DrawLine(p,
                    c + (float)Math.Cos(a) * rIn, c + (float)Math.Sin(a) * rIn,
                    c + (float)Math.Cos(a) * rOut, c + (float)Math.Sin(a) * rOut);
        }
    }
}

sealed class RepoList : ScrollableControl
{
    public List<Repo> Repos = new List<Repo>();
    public readonly HashSet<Group> Collapsed = new HashSet<Group>();
    public Theme Theme;
    public float S = 1;
    public Font NameFont, CaptionFont, LabelFont, GroupFont;
    int RowH { get { return (int)(44 * S); } }
    int HeadH { get { return (int)(36 * S); } }
    Group? hoverGroup;

    // Mỗi dòng là tiêu đề nhóm (Repo == null) hoặc 1 repo.
    sealed class Row { public Group Group; public Repo Repo; public int Y, H; }
    List<Row> rows = new List<Row>();

    public RepoList()
    {
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer |
                 ControlStyles.UserPaint | ControlStyles.ResizeRedraw | ControlStyles.Selectable, true);
        AutoScroll = true;
    }

    public void Reload()
    {
        rows = new List<Row>();
        int y = (int)(4 * S);
        foreach (var g in Groups.All)
        {
            var items = Repos.Where(r => r.Group == g).ToList();
            if (items.Count == 0) continue;
            rows.Add(new Row { Group = g, Y = y, H = HeadH }); y += HeadH;
            if (Collapsed.Contains(g)) continue;
            foreach (var r in items) { rows.Add(new Row { Group = g, Repo = r, Y = y, H = RowH }); y += RowH; }
        }
        AutoScrollMinSize = new Size(0, y + (int)(8 * S));
        Invalidate();
    }

    Row HitTest(Point p)
    {
        int y = p.Y - AutoScrollPosition.Y;
        return rows.FirstOrDefault(r => y >= r.Y && y < r.Y + r.H);
    }

    protected override void OnMouseEnter(EventArgs e) { Focus(); base.OnMouseEnter(e); }
    protected override void OnScroll(ScrollEventArgs se) { Invalidate(); base.OnScroll(se); }
    protected override void OnMouseWheel(MouseEventArgs e) { base.OnMouseWheel(e); Invalidate(); }

    protected override void OnMouseMove(MouseEventArgs e)
    {
        var row = HitTest(e.Location);
        Group? h = row != null && row.Repo == null ? row.Group : (Group?)null;
        Cursor = h != null ? Cursors.Hand : Cursors.Default;
        if (h != hoverGroup) { hoverGroup = h; Invalidate(); }
        base.OnMouseMove(e);
    }

    protected override void OnMouseLeave(EventArgs e) { hoverGroup = null; Invalidate(); base.OnMouseLeave(e); }

    protected override void OnMouseClick(MouseEventArgs e)
    {
        var row = HitTest(e.Location);
        if (row != null && row.Repo == null && e.Button == MouseButtons.Left)
        {
            if (!Collapsed.Remove(row.Group)) Collapsed.Add(row.Group);
            Reload();
        }
        base.OnMouseClick(e);
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics;
        g.Clear(Theme.ListBg);
        int dy = AutoScrollPosition.Y;
        int pad = (int)(16 * S), icon = (int)(17 * S), gap = (int)(10 * S);
        int textX = pad + icon + gap;
        using (var sep = new Pen(Theme.Separator))
        {
            for (int i = 0; i < rows.Count; i++)
            {
                var row = rows[i];
                int y = row.Y + dy;
                if (y + row.H < 0 || y > Height) continue;
                if (row.Repo == null) { PaintGroup(g, row.Group, y, row.H, pad, icon, gap); continue; }

                var r = row.Repo;
                var color = r.State.Color(Theme);
                Draw.StateIcon(g, r.State.Kind, new RectangleF(pad, y + (RowH - icon) / 2f, icon, icon), color);

                var labelSize = TextRenderer.MeasureText(g, r.State.Label, LabelFont);
                int labelX = Width - pad - labelSize.Width;
                TextRenderer.DrawText(g, r.State.Label, LabelFont,
                    new Rectangle(labelX, y, labelSize.Width + 2, RowH), color,
                    TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.NoPadding);

                int textW = Math.Max(0, labelX - gap - textX);
                int nameH = NameFont.Height, capH = CaptionFont.Height;
                int ty = y + (RowH - nameH - capH) / 2;
                TextRenderer.DrawText(g, r.Name, NameFont, new Rectangle(textX, ty, textW, nameH), Theme.Text,
                    TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPadding);
                TextRenderer.DrawText(g, r.Branch, CaptionFont, new Rectangle(textX, ty + nameH, textW, capH), Theme.Secondary,
                    TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPadding);

                if (i + 1 < rows.Count && rows[i + 1].Repo != null)
                    g.DrawLine(sep, textX, y + RowH - 1, Width - pad, y + RowH - 1);
            }
        }
    }

    // Tiêu đề nhóm kiểu section của sidebar macOS: chevron, tên, số repo, tổng commit chờ pull.
    void PaintGroup(Graphics g, Group grp, int y, int h, int pad, int icon, int gap)
    {
        var items = Repos.Where(r => r.Group == grp).ToList();
        bool collapsed = Collapsed.Contains(grp);
        var bg = Theme.Dark ? Color.FromArgb(44, 44, 46) : Color.FromArgb(246, 246, 248);
        if (hoverGroup == grp) bg = Theme.Dark ? Color.FromArgb(54, 54, 56) : Color.FromArgb(238, 238, 241);
        using (var b = new SolidBrush(bg)) g.FillRectangle(b, 0, y, Width, h);
        using (var p = new Pen(Theme.Separator)) { g.DrawLine(p, 0, y, Width, y); g.DrawLine(p, 0, y + h - 1, Width, y + h - 1); }

        // Chevron: ▸ khi thu gọn, ▾ khi mở.
        g.SmoothingMode = SmoothingMode.AntiAlias;
        float cx = pad + icon / 2f, cy = y + h / 2f, k = 4 * S;
        using (var pen = new Pen(Theme.Secondary, 1.8f * S) { StartCap = LineCap.Round, EndCap = LineCap.Round, LineJoin = LineJoin.Round })
            g.DrawLines(pen, collapsed
                ? new[] { new PointF(cx - k / 2, cy - k), new PointF(cx + k / 2, cy), new PointF(cx - k / 2, cy + k) }
                : new[] { new PointF(cx - k, cy - k / 2), new PointF(cx, cy + k / 2), new PointF(cx + k, cy - k / 2) });

        int textX = pad + icon + gap;
        string title = Groups.Title(grp);
        var tSize = TextRenderer.MeasureText(g, title, GroupFont);
        TextRenderer.DrawText(g, title, GroupFont, new Rectangle(textX, y, tSize.Width + 2, h), Theme.Text,
            TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.NoPadding);
        TextRenderer.DrawText(g, items.Count + " repo", CaptionFont,
            new Rectangle(textX + tSize.Width + (int)(8 * S), y, (int)(120 * S), h), Theme.Secondary,
            TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.NoPadding);

        int behind = items.Where(r => r.State.Kind == Kind.Behind || r.State.Kind == Kind.Dirty).Sum(r => r.State.N);
        int pulled = items.Where(r => r.State.Kind == Kind.Pulled).Sum(r => r.State.N);
        int working = items.Count(r => r.State.Kind == Kind.Working);
        string right; Color rc;
        if (working > 0) { right = "Đang chạy " + working + "…"; rc = Theme.Secondary; }
        else if (behind > 0) { right = behind + " commit chờ pull" + (pulled > 0 ? " · đã pull " + pulled : ""); rc = Theme.Blue; }
        else if (pulled > 0) { right = "Đã pull " + pulled + " commit"; rc = Theme.Green; }
        else { right = "0 chờ pull"; rc = Theme.Secondary; }
        var rSize = TextRenderer.MeasureText(g, right, LabelFont);
        TextRenderer.DrawText(g, right, LabelFont, new Rectangle(Width - pad - rSize.Width, y, rSize.Width + 2, h), rc,
            TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.NoPadding);
    }
}

// Hộp xác nhận kiểu alert macOS: icon app, tiêu đề đậm, mô tả, nút huỷ + nút hành động.
sealed class MacAlert : Form
{
    MacAlert(Theme t, float s, Icon icon, string title, string message, string action, bool destructive)
    {
        Text = "";
        FormBorderStyle = FormBorderStyle.FixedDialog;
        MaximizeBox = MinimizeBox = ShowInTaskbar = false;
        ControlBox = false;
        AutoScaleMode = AutoScaleMode.None;
        StartPosition = FormStartPosition.CenterParent;
        BackColor = t.Window;
        int w = (int)(300 * s), pad = (int)(20 * s);
        var titleFont = new Font("Segoe UI", 10.5f, FontStyle.Bold);
        var msgFont = new Font("Segoe UI", 8.25f);
        var flags = TextFormatFlags.WordBreak | TextFormatFlags.HorizontalCenter | TextFormatFlags.NoPadding;
        int iconSz = (int)(56 * s), textW = w - pad * 2;
        int titleH = TextRenderer.MeasureText(title, titleFont, new Size(textW, 0), flags).Height;
        int msgH = TextRenderer.MeasureText(message, msgFont, new Size(textW, 0), flags).Height;
        int yTitle = pad + iconSz + (int)(12 * s), yMsg = yTitle + titleH + (int)(6 * s);
        int btnH = (int)(28 * s), btnGap = (int)(8 * s);
        int yBtn = yMsg + msgH + (int)(18 * s);

        var actionBtn = new MacButton { Text = action, Prominent = true, Destructive = destructive, Theme = t };
        var cancelBtn = new MacButton { Text = "Huỷ", Theme = t };
        foreach (var b in new[] { actionBtn, cancelBtn })
        {
            b.Font = new Font("Segoe UI", 9f);
            b.Size = new Size(textW, btnH);
            Controls.Add(b);
        }
        actionBtn.Location = new Point(pad, yBtn);
        cancelBtn.Location = new Point(pad, yBtn + btnH + btnGap);
        actionBtn.Click += delegate { DialogResult = DialogResult.OK; };
        cancelBtn.Click += delegate { DialogResult = DialogResult.Cancel; };
        ClientSize = new Size(w, cancelBtn.Bottom + pad);

        Paint += (o, e) =>
        {
            var g = e.Graphics;
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            if (icon != null)
                using (var big = new Icon(icon, 256, 256))
                    g.DrawIcon(big, new Rectangle((w - iconSz) / 2, pad, iconSz, iconSz));
            TextRenderer.DrawText(g, title, titleFont, new Rectangle(pad, yTitle, textW, titleH), t.Text, flags);
            TextRenderer.DrawText(g, message, msgFont, new Rectangle(pad, yMsg, textW, msgH), t.Text, flags);
        };
        KeyPreview = true;
        KeyDown += (o, e) =>
        {
            if (e.KeyCode == Keys.Escape) DialogResult = DialogResult.Cancel;
            else if (e.KeyCode == Keys.Enter) DialogResult = DialogResult.OK;
        };
        if (t.Dark)
            HandleCreated += delegate { int on = 1; MainForm.DwmSetWindowAttribute(Handle, 20, ref on, 4); };
    }

    public static bool Confirm(Form owner, Theme t, float s, string title, string message, string action, bool destructive)
    {
        using (var a = new MacAlert(t, s, owner.Icon, title, message, action, destructive))
            return a.ShowDialog(owner) == DialogResult.OK;
    }
}

sealed class MainForm : Form
{
    readonly Theme theme = Theme.Current();
    readonly float s;
    readonly Panel header = new Panel();
    readonly MacButton fetchBtn = new MacButton { Text = "Fetch" };
    readonly MacButton pullBtn = new MacButton { Text = "Pull", Prominent = true };
    readonly MacButton syncBtn = new MacButton { Text = "1:1" };
    readonly ToolTip tip = new ToolTip();
    readonly Spinner spinner = new Spinner { Visible = false };
    readonly RepoList list = new RepoList();
    readonly Font titleFont, subFont;
    List<Repo> repos = new List<Repo>();
    string scanNote;
    bool busy;

    [DllImport("dwmapi.dll")]
    internal static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int value, int size);

    public MainForm()
    {
        using (var g = CreateGraphics()) s = g.DpiX / 96f;
        Text = "Pull All Repos";
        AutoScaleMode = AutoScaleMode.None;
        Font = new Font("Segoe UI", 9.75f);
        BackColor = theme.Window;
        ClientSize = new Size((int)(600 * s), (int)(720 * s));
        MinimumSize = SizeFromClientSize(new Size((int)(520 * s), (int)(480 * s)));
        StartPosition = FormStartPosition.CenterScreen;
        try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { }

        titleFont = new Font("Segoe UI", 14f, FontStyle.Bold);
        subFont = new Font("Segoe UI", 8.25f);

        header.Dock = DockStyle.Top;
        header.Height = (int)(64 * s);
        header.BackColor = theme.Window;
        header.Paint += PaintHeader;
        header.Resize += delegate { LayoutHeader(); header.Invalidate(); };
        typeof(Panel).GetProperty("DoubleBuffered", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance)
            .SetValue(header, true, null);

        foreach (var b in new[] { fetchBtn, pullBtn, syncBtn })
        {
            b.Theme = theme;
            b.Font = new Font("Segoe UI", 9f);
            b.Size = new Size((int)(64 * s), (int)(26 * s));
            header.Controls.Add(b);
        }
        spinner.Theme = theme;
        spinner.Size = new Size((int)(16 * s), (int)(16 * s));
        header.Controls.Add(spinner);
        fetchBtn.Click += delegate { Fetch(); };
        pullBtn.Click += delegate { Pull(); };
        syncBtn.Width = (int)(48 * s);
        syncBtn.Click += delegate { ConfirmSyncMobile(); };
        tip.SetToolTip(syncBtn, "Repo mobile: pull dev/dev_new/production, về production, xoá worktree và nhánh phụ local");

        var divider = new Panel { Dock = DockStyle.Top, Height = 1, BackColor = theme.Dark ? Color.Black : Color.FromArgb(210, 210, 210) };

        list.Dock = DockStyle.Fill;
        list.Theme = theme;
        list.S = s;
        list.NameFont = new Font("Segoe UI Semibold", 9.75f);
        list.CaptionFont = new Font("Segoe UI", 8.25f);
        list.LabelFont = new Font("Segoe UI", 9f);
        list.GroupFont = new Font("Segoe UI Semibold", 10.5f);

        Controls.Add(list);
        Controls.Add(divider);
        Controls.Add(header);

        Scan();
        Shown += delegate { Fetch(); };
    }

    protected override void OnHandleCreated(EventArgs e)
    {
        base.OnHandleCreated(e);
        if (theme.Dark)
        {
            int on = 1;
            DwmSetWindowAttribute(Handle, 20, ref on, 4); // DWMWA_USE_IMMERSIVE_DARK_MODE
        }
    }

    void LayoutHeader()
    {
        int pad = (int)(16 * s), gap = (int)(8 * s);
        int cy = header.Height / 2;
        syncBtn.Location = new Point(header.Width - pad - syncBtn.Width, cy - syncBtn.Height / 2);
        pullBtn.Location = new Point(syncBtn.Left - gap - pullBtn.Width, cy - pullBtn.Height / 2);
        fetchBtn.Location = new Point(pullBtn.Left - gap - fetchBtn.Width, cy - fetchBtn.Height / 2);
        spinner.Location = new Point(fetchBtn.Left - gap - (int)(4 * s) - spinner.Width, cy - spinner.Height / 2);
    }

    void PaintHeader(object sender, PaintEventArgs e)
    {
        var g = e.Graphics;
        int pad = (int)(16 * s);
        int maxW = spinner.Left - pad - (int)(8 * s);
        int th = titleFont.Height, sh = subFont.Height;
        int y = (header.Height - th - sh) / 2;
        TextRenderer.DrawText(g, repos.Count + " repo", titleFont, new Rectangle(pad, y, maxW, th), theme.Text,
            TextFormatFlags.SingleLine | TextFormatFlags.NoPadding);
        int behind = repos.Where(r => r.State.Kind == Kind.Behind).Sum(r => r.State.N);
        string sub = behind > 0 ? behind + " commit đang chờ pull" : (scanNote ?? Config.Root);
        TextRenderer.DrawText(g, sub, subFont, new Rectangle(pad, y + th, maxW, sh), theme.Secondary,
            TextFormatFlags.SingleLine | TextFormatFlags.NoPadding |
            (behind > 0 ? TextFormatFlags.EndEllipsis : TextFormatFlags.PathEllipsis));
    }

    // Tìm .git trong Root tới 3 cấp (giống find -maxdepth 3 bản macOS).
    static void FindRepos(string dir, int depth, List<string> found)
    {
        if (depth > 2) return;
        string[] subs;
        try { subs = Directory.GetDirectories(dir); } catch { return; }
        foreach (var d in subs)
        {
            var name = Path.GetFileName(d);
            if (name.StartsWith(".") || name == "node_modules") continue;
            if (Directory.Exists(Path.Combine(d, ".git")) || File.Exists(Path.Combine(d, ".git"))) found.Add(d);
            FindRepos(d, depth + 1, found);
        }
    }

    // Danh sách repo = mọi repo trong Root + repo bookmark trong SourceTree.
    void Scan()
    {
        scanNote = null;
        var paths = new List<string>();
        if (Directory.Exists(Config.Root)) FindRepos(Config.Root, 0, paths);
        else scanNote = "Không tìm thấy " + Config.Root;
        if (File.Exists(Config.Bookmarks))
        try
        {
            var doc = XDocument.Load(Config.Bookmarks);
            foreach (var node in doc.Descendants().Where(x => x.Name.LocalName == "TreeViewNode"))
            {
                var path = node.Elements().FirstOrDefault(x => x.Name.LocalName == "Path");
                var type = node.Elements().FirstOrDefault(x => x.Name.LocalName == "RepoType");
                if (path == null || (type != null && type.Value != "Git")) continue;
                paths.Add(path.Value.Trim().TrimEnd('\\'));
            }
        }
        catch (Exception e)
        {
            scanNote = "Lỗi đọc bookmarks: " + e.Message;
        }

        var found = paths
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .Where(p => !Config.Excluded.Contains(Path.GetFileName(p)))
            .Where(p => Directory.Exists(Path.Combine(p, ".git")) || File.Exists(Path.Combine(p, ".git")))
            .OrderBy(p => p, StringComparer.OrdinalIgnoreCase)
            .ToList();
        // Lấy remote + nhánh song song (~50 repo, gọi tuần tự thì app đứng vài giây).
        var remotes = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        var branches = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        Parallel.ForEach(found, new ParallelOptions { MaxDegreeOfParallelism = Config.MaxParallel }, p =>
        {
            var remote = Git.Run(p, "remote", "get-url", "origin").Item2;
            var branch = Git.Run(p, "branch", "--show-current").Item2;
            lock (remotes) { remotes[p] = remote; branches[p] = branch; }
        });
        // Bỏ repo trùng remote (vd. bản clone thứ 2 của cùng repo).
        var seenRemotes = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        var repos = found
            .Where(p =>
            {
                var remote = remotes[p].TrimEnd('/');
                if (remote.EndsWith(".git")) remote = remote.Substring(0, remote.Length - 4);
                return remote.Length == 0 || seenRemotes.Add(remote);
            })
            .Select(p => new Repo { Path = p, Group = Groups.Of(Path.GetFileName(p), remotes[p]), Branch = branches[p] })
            // Theo nhóm; mobile sort theo cặp module/lib, BE/FE theo tên.
            .OrderBy(r => r.Group)
            .ThenBy(r => r.Group == Group.Mobile ? SortKey(r.Path) : r.Name, StringComparer.OrdinalIgnoreCase)
            .ToList();
        var old = this.repos.ToDictionary(r => r.Path, StringComparer.OrdinalIgnoreCase);
        foreach (var r in repos)
        {
            Repo prev;
            if (old.TryGetValue(r.Path, out prev)) r.State = prev.State;
        }
        this.repos = repos;
        list.Repos = repos;
        list.Reload();
        header.Invalidate();
    }

    // Sort repo mobile: app, blazey-lib, common-widgets đứng đầu; còn lại gom theo tên gốc
    // (bỏ "-lib") để module và lib của nó đứng cạnh nhau: expense, expense-lib, sales, sales-lib…
    static string SortKey(string path)
    {
        var b = Path.GetFileName(path);
        if (b.StartsWith(Config.MobilePrefix)) b = b.Substring(Config.MobilePrefix.Length);
        var pinned = new[] { "app", "blazey-lib", "common-widgets" };
        int pin = Array.IndexOf(pinned, b);
        if (pin >= 0) return "0-" + pin;
        bool isLib = b.EndsWith("-lib");
        var stem = isLib ? b.Substring(0, b.Length - 4) : b;
        return "1-" + stem + (isLib ? "\u0001lib" : "\u0000");
    }

    void SetBusy(bool value)
    {
        busy = value;
        fetchBtn.Enabled = pullBtn.Enabled = syncBtn.Enabled = !value;
        spinner.Visible = value;
        header.Invalidate();
    }

    void RunAll(Func<string, RepoState> work, Func<Repo, bool> only = null)
    {
        if (busy) return;
        if (only == null) Scan();
        SetBusy(true);
        var targets = repos.Where(r => only == null || only(r)).ToList();
        foreach (var r in targets) r.State = RepoState.Working;
        list.Invalidate();

        var gate = new SemaphoreSlim(Config.MaxParallel);
        var tasks = targets.Select(r => Task.Run(() =>
        {
            gate.Wait();
            try
            {
                var st = work(r.Path);
                var br = Git.Run(r.Path, "branch", "--show-current").Item2;
                BeginInvoke(new Action(() => { r.State = st; r.Branch = br; list.Invalidate(); header.Invalidate(); }));
            }
            finally { gate.Release(); }
        })).ToArray();

        if (tasks.Length == 0) { SetBusy(false); return; }
        Task.Factory.ContinueWhenAll(tasks, _ => BeginInvoke(new Action(() => SetBusy(false))));
    }

    static RepoState Status(string d)
    {
        if (Git.Run(d, "rev-parse", "-q", "--verify", "@{u}").Item1 != 0) return RepoState.NoUpstream;
        int n;
        int.TryParse(Git.Run(d, "rev-list", "--count", "HEAD..@{u}").Item2, out n);
        if (n == 0) return RepoState.UpToDate;
        if (Git.Run(d, "status", "--porcelain", "--untracked-files=no").Item2.Length > 0) return RepoState.Dirty(n);
        return RepoState.Behind(n);
    }

    static RepoState FetchOne(string d)
    {
        var res = Git.Run(d, "fetch", "--all", "--prune", "-q");
        if (res.Item1 == 0) return null;
        var m = res.Item2;
        if (m.Contains("could not read Password") || m.Contains("Authentication failed") ||
            m.Contains("terminal prompts disabled") || m.Contains("cancelled dialog"))
            return RepoState.Error("Chưa đăng nhập GitHub");
        if (m.Contains("not found")) return RepoState.Error("Repo không tồn tại");
        if (m.Contains("Could not resolve host") || m.Contains("unable to access"))
            return RepoState.Error("Lỗi mạng");
        return RepoState.Error("Fetch lỗi");
    }

    void Fetch()
    {
        RunAll(d => FetchOne(d) ?? Status(d));
    }

    void Pull()
    {
        RunAll(d =>
        {
            var err = FetchOne(d);
            if (err != null) return err;
            var st = Status(d);
            if (st.Kind != Kind.Behind) return st;
            if (Git.Run(d, "merge", "--ff-only", "-q", "@{u}").Item1 != 0) return RepoState.Error("Lệch nhánh, pull tay");
            return RepoState.Pulled(st.N);
        });
    }

    void ConfirmSyncMobile()
    {
        if (busy) return;
        if (MacAlert.Confirm(this, theme, s, "1:1 cho các repo mobile?",
            "Pull dev, dev_new, production; chuyển về production; xoá worktree phụ và nhánh phụ ở local. " +
            "Nhánh có commit chưa push và worktree còn thay đổi sẽ được giữ.",
            "Chạy 1:1", true))
            SyncMobile();
    }

    static bool Ok(string d, params string[] args) { return Git.Run(d, args).Item1 == 0; }

    // Nhánh b đã merge vào nhánh chính m: merge thêm không đổi gì (merge thường, squash),
    // hoặc mọi commit đã có trong m theo patch (rebase, cherry-pick).
    static bool Merged(string d, string b, string m)
    {
        var tree = Git.Run(d, "merge-tree", "--write-tree", m, b);
        if (tree.Item1 == 0 && tree.Item2 == Git.Run(d, "rev-parse", m + "^{tree}").Item2) return true;
        var cherry = Git.Run(d, "cherry", m, b);
        return cherry.Item1 == 0 && !cherry.Item2.Split('\n').Any(l => l.StartsWith("+"));
    }

    // 1:1 cho repo mobile: pull dev/dev_new/production, chuyển về production,
    // xoá worktree phụ và nhánh local khác (chỉ local; nhánh chưa merge và chưa push thì giữ).
    void SyncMobile()
    {
        RunAll(d =>
        {
            var err = FetchOne(d);
            if (err != null) return err;
            if (Git.Run(d, "status", "--porcelain", "--untracked-files=no").Item2.Length > 0)
                return RepoState.Warn("Có thay đổi local, bỏ qua");
            Func<string, bool> hasLocal = b => Ok(d, "rev-parse", "-q", "--verify", "refs/heads/" + b);
            var mains = Config.MainBranches.Where(b => Ok(d, "rev-parse", "-q", "--verify", "refs/remotes/origin/" + b)).ToList();
            if (!mains.Contains("production")) return RepoState.Error("Không có origin/production");
            bool switched = hasLocal("production")
                ? Ok(d, "switch", "-q", "production")
                : Ok(d, "switch", "-q", "-c", "production", "--track", "origin/production");
            if (!switched) return RepoState.Error("Không chuyển được production");

            var notes = new List<string>();
            // Worktree phụ: không force, worktree còn thay đổi thì giữ.
            var wts = Git.Run(d, "worktree", "list", "--porcelain").Item2
                .Split('\n').Select(l => l.TrimEnd('\r')).Where(l => l.StartsWith("worktree "))
                .Select(l => l.Substring(9)).ToList();
            int wtRemoved = 0;
            foreach (var wt in wts.Skip(1))
            {
                if (Ok(d, "worktree", "remove", wt)) wtRemoved++;
                else notes.Add("giữ worktree " + Path.GetFileName(wt.TrimEnd('/', '\\')));
            }
            Git.Run(d, "worktree", "prune");

            // Pull nhánh chính, chỉ fast-forward.
            foreach (var b in mains)
            {
                bool ok = b == "production"
                    ? Ok(d, "merge", "--ff-only", "-q", "origin/production")
                    : Ok(d, "fetch", "-q", "origin", b + ":" + b);
                if (ok) Git.Run(d, "branch", "-q", "-u", "origin/" + b, b);
                else notes.Add(b + " lệch, pull tay");
            }

            // Nhánh local khác: xoá nếu đã merge vào nhánh chính hoặc mọi commit đã có trên remote.
            int deleted = 0;
            var locals = Git.Run(d, "for-each-ref", "--format=%(refname:short)", "refs/heads").Item2
                .Split('\n').Select(l => l.Trim()).Where(l => l.Length > 0 && !Config.MainBranches.Contains(l));
            foreach (var b in locals)
            {
                bool pushed = Git.Run(d, "rev-list", "--count", b, "--not", "--remotes").Item2 == "0";
                if (!pushed && !mains.Any(m => Merged(d, b, "origin/" + m))) notes.Add("giữ " + b + " (chưa merge)");
                else if (Ok(d, "branch", "-q", "-D", b)) deleted++;
                else notes.Add("không xoá được " + b);
            }
            var summary = "1:1 xong, xoá " + deleted + " nhánh, " + wtRemoved + " worktree";
            return notes.Count == 0 ? RepoState.Synced(summary) : RepoState.Warn(summary + " · " + string.Join(", ", notes));
        }, r => r.Name.StartsWith(Config.MobilePrefix));
    }
}

static class Program
{
    [DllImport("user32.dll")]
    static extern bool SetProcessDPIAware();

    [STAThread]
    static void Main()
    {
        try { SetProcessDPIAware(); } catch { }
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        Application.Run(new MainForm());
    }
}
