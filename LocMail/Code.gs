// Gom mail theo người gửi vào nhãn (folder) riêng trong Gmail và bỏ khỏi Inbox.
// Chạy hàm setup() một lần: mỗi quy tắc tạo nhãn, tạo filter cho mail mới, dọn mail cũ trong Inbox.
// Chạy lại không sao: nhãn và filter đã có thì bỏ qua.

const RULES = [
  { label: 'GitHub', from: 'github.com' },                // notifications@github.com, noreply@github.com, ...
  { label: 'Blazeup', from: '"Blazeup Notification"' },   // thông báo ticket BLAZ11-…
];

function setup() {
  // Tài khoản chưa có filter nào thì API trả về null.
  const filters = (Gmail.Users.Settings.Filters.list('me') || {}).filter || [];
  RULES.forEach(rule => {
    const labelId = getOrCreateLabel_(rule.label);
    createFilterIfMissing_(rule, labelId, filters);
    moveExisting_(rule, labelId);
  });
}

function getOrCreateLabel_(name) {
  const labels = Gmail.Users.Labels.list('me').labels || [];
  const found = labels.find(l => l.name === name);
  if (found) return found.id;
  return Gmail.Users.Labels.create({
    name,
    labelListVisibility: 'labelShow',
    messageListVisibility: 'show',
  }, 'me').id;
}

function createFilterIfMissing_(rule, labelId, filters) {
  const exists = filters.some(f =>
    f.criteria && f.criteria.from === rule.from &&
    f.action && (f.action.addLabelIds || []).includes(labelId));
  if (exists) {
    console.log(`[${rule.label}] Filter đã tồn tại, bỏ qua.`);
    return;
  }
  Gmail.Users.Settings.Filters.create({
    criteria: { from: rule.from },
    action: { addLabelIds: [labelId], removeLabelIds: ['INBOX'] },
  }, 'me');
  console.log(`[${rule.label}] Đã tạo filter cho mail mới.`);
}

// Gmail filter chỉ áp dụng cho mail mới, nên mail đang nằm trong Inbox phải chuyển tay.
function moveExisting_(rule, labelId) {
  const ids = [];
  let pageToken;
  do {
    const res = Gmail.Users.Messages.list('me', {
      q: `from:${rule.from} in:inbox`,
      maxResults: 500,
      pageToken,
    });
    (res.messages || []).forEach(m => ids.push(m.id));
    pageToken = res.nextPageToken;
  } while (pageToken);

  for (let i = 0; i < ids.length; i += 1000) {
    Gmail.Users.Messages.batchModify({
      ids: ids.slice(i, i + 1000),
      addLabelIds: [labelId],
      removeLabelIds: ['INBOX'],
    }, 'me');
  }
  console.log(`[${rule.label}] Đã chuyển ${ids.length} mail cũ vào nhãn "${rule.label}".`);
}
