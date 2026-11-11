// Chạy bằng JavaScriptCore (`jsc -m`) trong thư mục chứa các ES module GỐC của
// https://tuvi-ai-three.vercel.app — được gọi bởi crawler/tuvi_xam_build.py.
// Không viết lại logic ghép lời giải: gọi thẳng hàm của web rồi in JSON ra stdout.
import {fortuneById,FORTUNE_INTENTS,GUIGU_RULESET,GUANYIN_CORPUS,GUIGU_CORPUS} from './fortune-draw.js';
import {explainFortune,FORTUNE_READING_RULESET} from './fortune-reading.js';
import {literaryReading,FORTUNE_LITERARY_RULESET} from './fortune-literary.js';
import {fortuneDossier,FORTUNE_DOSSIER_RULESET} from './fortune-dossier.js';
import {poemColumns} from './fortune-poem-view.js';
import {fortuneRevealSummary} from './fortune-reveal.js';
import {fortuneReportText} from './fortune-report.js';
import {FORTUNE_EDITION_BINDINGS,fortuneSignature} from './fortune-edition-bindings.js';

// Cùng thuật toán FNV-1a với fortuneSignature của web — để test Dart so khớp báo cáo TXT.
const fnv=s=>{let h=2166136261;for(const c of s){h^=c.codePointAt(0);h=Math.imul(h,16777619);}return (h>>>0).toString(16).padStart(8,'0');};
// Nhãn chủ đề đưa vào báo cáo: web chỉ dựng 'general' với đúng câu này.
const reportLabel=intent=>intent==='general'?'Ý nghĩa chung của quẻ':FORTUNE_INTENTS[intent][0];
const same=(a,b)=>JSON.stringify(a)===JSON.stringify(b);
const pick=(o,keys)=>Object.fromEntries(keys.filter(k=>o[k]!==undefined&&o[k]!==null).map(k=>[k,o[k]]));

const out={meta:{
  generatedFrom:'https://tuvi-ai-three.vercel.app',
  intents:Object.fromEntries(Object.entries(FORTUNE_INTENTS).map(([k,v])=>[k,{label:v[0],guide:v[1],reportLabel:reportLabel(k)}])),
  rulesets:{guigu:GUIGU_RULESET,reading:FORTUNE_READING_RULESET,literary:FORTUNE_LITERARY_RULESET,dossier:FORTUNE_DOSSIER_RULESET},
  counts:{guanyin:GUANYIN_CORPUS.length,guigu:GUIGU_CORPUS.length},
  index:{}
},systems:{}};

for(const system of ['guanyin','guigu']){
  const sticks=[],index=[];
  for(let id=1;id<=100;id++){
    const f=fortuneById(id,system);
    if(f.id!==id)throw Error(`Sai số quẻ ${system} ${id}`);
    // Khoá nhận diện ấn bản của web: thơ + nguồn phải đúng chữ ký đã ghi.
    const signature=fortuneSignature(f);
    if(FORTUNE_EDITION_BINDINGS[system][id-1]!==signature)throw Error(`Chữ ký ấn bản không khớp: ${system} ${id}`);
    const literary=literaryReading(f),columns=poemColumns(f,literary),reveal=fortuneRevealSummary(f);
    const intents={};let general=null,traditional=null,dossierVersion='';
    for(const intent of Object.keys(FORTUNE_INTENTS)){
      const reading=explainFortune(f,intent),dossier=fortuneDossier(f,reading,literary);
      const report=fortuneReportText(f,literary,dossier,reportLabel(intent));
      traditional=dossier.traditionalExplanation||null;dossierVersion=dossier.version;
      const entry={reading:pick(reading,['tag','focus','reason','apply','applyPlain','avoid','contextTitle','context','question','review']),contextTheme:dossier.contextTheme,reportHash:fnv(report),reportLength:[...report].length};
      if(intent==='general'){general=dossier.sections;entry.sections=dossier.sections;}
      else{
        // Chỉ lưu chương khác với bản 'general' để file gọn; Dart ghép lại theo id.
        if(dossier.sections.length!==general.length||dossier.sections.some((s,i)=>s.id!==general[i].id))throw Error('Thứ tự chương đổi theo chủ đề');
        entry.sections=dossier.sections.filter((s,i)=>!same(s,general[i]));
      }
      intents[intent]=entry;
    }
    sticks.push({
      id,system,signature,
      title:f.title,titleHan:f.titleHan||'',heading:f.heading||'',grade:f.grade||'',
      stems:f.stems||'',hexagram:f.hexagram||'',
      poem:f.poem,meaning:f.meaning,action:f.action,
      source:f.source,sourceScope:f.sourceScope,version:f.version||GUIGU_RULESET,
      literary:{version:literary.version,translation:literary.translation,translationLabel:literary.translationLabel,
        translationVersion:literary.translationProvenance?literary.translationProvenance.version:'',
        unresolved:literary.translationProvenance?literary.translationProvenance.unresolved:[],
        notes:literary.notes,analysis:literary.analysis},
      columns,reveal,
      traditional:traditional?pick(traditional,['original','translation','note','retrievedFrom','lang','version']):null,
      dossierVersion,intents
    });
    index.push({id,title:f.title,titleHan:f.titleHan||'',grade:f.grade||'',summary:reveal.meaning});
  }
  out.systems[system]=sticks;out.meta.index[system]=index;
}
print(JSON.stringify(out));
