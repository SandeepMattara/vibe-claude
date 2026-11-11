// Lớp API mỏng cho app Flutter: chỉ gọi lại các hàm GỐC của website và trả JSON.
// Không viết thêm logic luận giải ở đây. Tệp này được crawler/tuvi_bundle.py ghép vào bundle.
import {ALL_KEYS,TOPICS,PALACE_NAMES,MOBILE_PALACE_ORDER,findPalace,fourPalaceContext,topicData,portraitPrompt,fileStem,exportData,reportText,setState} from './app.js';
import {makeRuleReading,ruleReadingText,ORIGINAL_READING_SOURCE} from './rule-reading.js';
import {makeForecastReport,forecastReportToText,FORECAST_REPORT_RULESET} from './forecast-report.js';
import {birthPayloadForForecast,renderSchools,renderBaziLuck,renderForecast,readingExtensions} from './fortune-ui.js';
import {getCycleInterpretation} from './rule-engine.js';
import {buildChartSvg,chartVectorDimensions,CHART_VISUAL_RULESET} from './chart-svg.js';
import {spouseVisualContext} from './spouse-prompt.js';
import {makeTraditionalReading,makeTwelveReadings,KNOWLEDGE_SOURCES} from './traditional-interpretation.js';
import {makeDetailedReading,detailedReadingToText,makeCycleEssay,DETAILED_RULESET} from './detailed-interpretation.js';
import {makeBaziReading,baziReadingToText,BAZI_READING_RULESET} from './bazi-interpretation.js';
import {makeBaziReasoning} from './bazi-reasoning.js';
import {makePalaceDossier,PALACE_DOSSIER_RULESET} from './palace-dossier.js';
import {makeZiweiCaseReading,makeZiweiTwelveCaseReading,makeBaziCaseReading,CASE_RULESET} from './case-interpretation.js';
import {makeLifeTopicReading,LIFE_READING_RULESET} from './life-topic-interpretation.js';
import {makeRelationshipReading,relationshipText,relationshipEvidence,RELATIONSHIPS,RELATIONSHIP_VERSION,hasFourPillars} from './relationship-reading.js';
import {confirmedChart} from './confirmed-chart.js';
import {personalDay,purposeVerdict,PURPOSES} from './calendar-personal.js';
import {makeChart} from './tuvi_chart_local.js';

const state=a=>setState({result:a.result,forecastInfo:a.forecastInfo,portraitMode:a.portraitMode,referenceYear:a.referenceYear,autoReadings:a.autoReadings,answers:a.answers});

const api={
 // Lá số tính trên máy, cùng JSON với POST /api/chart (đầu vào = minimalPayload của app.js).
 makeChart(a){return makeChart(a)},

 // Hằng số + nhãn dùng cho giao diện.
 meta(){return {topics:TOPICS,allKeys:ALL_KEYS,palaceNames:PALACE_NAMES,mobilePalaceOrder:MOBILE_PALACE_ORDER,relationships:Object.fromEntries(Object.entries(RELATIONSHIPS).map(([k,v])=>[k,v.label])),purposes:PURPOSES,knowledgeSources:KNOWLEDGE_SOURCES,readingSource:ORIGINAL_READING_SOURCE,rulesets:{life:LIFE_READING_RULESET,detailed:DETAILED_RULESET,bazi:BAZI_READING_RULESET,dossier:PALACE_DOSSIER_RULESET,caseReading:CASE_RULESET,forecast:FORECAST_REPORT_RULESET,relationship:RELATIONSHIP_VERSION,chartVisual:CHART_VISUAL_RULESET}}},

 // Phần không-DOM của renderAutoReading (auto-reading.js) + renderReading (app.js).
 reading(a){state(a);const result=a.result,topic=a.topic||'overview';const deep=topicData(topic).deep;
  const group=topic==='allpalaces'?'palaces':topic==='bazi'?'bazi':'';
  const options=group==='palaces'?result.ziwei.palaces.map(p=>({id:p.name,label:'Cung '+p.name})):group==='bazi'?(deep.sections||[]).map((s,i)=>({id:s.id||String(i),label:s.title.replace(/^\d{1,2}\.\s*/,'')})):[];
  const selected=options.find(x=>x.id===a.selected)||options[0];
  const reading=makeRuleReading(result,topic,deep,selected?.id),key=[result.checksum,topic,selected?.id||''].join('|');
  return {topic,topicTitle:TOPICS[topic]||deep.title,group,options,selected:selected?.id||'',key,reading,text:ruleReadingText(reading)};},

 // makeForecastReport + phần "dấu vết" mà renderForecast (fortune-ui.js) hiển thị.
 forecast(a){const report=makeForecastReport(a.result,a.details,a.topic||'overview',a.date);const trace=getCycleInterpretation(a.result,a.details,report.interpretationTopic);return {report,trace,text:forecastReportToText(report)};},
 forecastPayload(a){return birthPayloadForForecast(a.birth,a.date)},

 // App không có LLM: chỉ giữ phần căn cứ theo quy tắc của cung Phu Thê, bỏ prompt tạo ảnh cho chatbot ngoài.
 spouse(a){state(a);return {context:spouseVisualContext(a.result)}},

 confirmedChart(a){return confirmedChart(a.result)},
 relationship(a){const report=makeRelationshipReading(a.a,a.b,a.relationship||'spouse');return {report,text:relationshipText(report),label:RELATIONSHIPS[a.relationship||'spouse'].label}},

 // Xuất tệp: đúng hàm reportText / exportData / fileStem của app.js.
 // Vì app không có chatbot/LLM nên cắt đúng khối "PROMPT CHÂN DUNG" và các khoá prompt / hỏi đáp khỏi bản xuất.
 reportText(a){state(a);const block='\nPROMPT CHÂN DUNG NGƯỜI BẠN ĐỜI\n'+portraitPrompt('all');let text=reportText();const at=text.indexOf(block);if(at>=0)text=text.slice(0,at).replace(/\n$/,'')+text.slice(at+block.length);return {text,fileStem:fileStem()}},
 exportJson(a){state(a);const data=exportData();delete data.spousePortraitPrompt;delete data.spousePromptRuleset;delete data.questionAnswers;return {json:JSON.stringify(data,null,2),fileStem:fileStem()}},
 chartSvg(a){return {svg:buildChartSvg(a.result,{interactive:false}),size:chartVectorDimensions(a.result)}},
 palaceContext(a){state(a);const p=a.result.ziwei.palaces.find(x=>x.position.join(',')===a.position);return fourPalaceContext(p)},
 topicPalace(a){state(a);return findPalace(a.topic)||null},

 // Các bộ luận gốc khác (web chỉ đưa vào tệp JSON xuất ra) — để app tra cứu khi cần.
 traditional(a){return makeTraditionalReading(a.result,a.topic||'overview')},
 twelve(a){return makeTwelveReadings(a.result)},
 detailed(a){return {reading:makeDetailedReading(a.result,a.topic||'overview'),text:detailedReadingToText(a.result,a.topic||'overview')}},
 dossier(a){return makePalaceDossier(a.result)},
 bazi(a){return {reading:makeBaziReading(a.result),text:baziReadingToText(a.result)}},
 baziReasoning(a){return makeBaziReasoning(a.result,a.selected||'bazi-case-main')},
 lifeTopic(a){return makeLifeTopicReading(a.result,a.topic||'overview',{referenceYear:a.referenceYear||2026})},
 ziweiCase(a){return makeZiweiCaseReading(a.result,a.topic||'overview')},
 ziweiTwelveCase(a){return makeZiweiTwelveCaseReading(a.result)},
 baziCase(a){return makeBaziCaseReading(a.result)},
 cycleEssay(a){return makeCycleEssay(a.result,a.details,a.topic||'overview')},
 schoolsHtml(a){return {html:renderSchools(a.result)}},
 baziLuckHtml(a){return {html:renderBaziLuck(a.result)}},
 forecastHtml(a){return {html:renderForecast(a.details,a.result.ruleset,a.result,a.topic||'overview',null,a.scopeNote||'')}},
 readingExtensionsHtml(a){return {html:readingExtensions(a.result,a.topic||'overview')}},

 // Dùng cho màn Ngày tốt (đối chiếu ngày với lá số).
 personalDay(a){return personalDay(a.day,a.result)},
 purposeVerdict(a){return purposeVerdict(a.day,a.purpose||'general',a.result||null)},
 hasFourPillars(a){return hasFourPillars(a.chart)},
 relationshipEvidence(a){return relationshipEvidence(a.report)},
};

// Cổng duy nhất cho Dart: vào chuỗi JSON, ra chuỗi JSON; lỗi không bao giờ ném ra ngoài.
function call(name,json){
 try{const fn=api[name];if(!fn)throw Error('Bộ luận không có hàm '+name);const value=fn(json?JSON.parse(json):{});return JSON.stringify({ok:true,value:value===undefined?null:value});}
 catch(e){return JSON.stringify({ok:false,error:String(e&&e.message||e)});}
}
export default {call,names:()=>Object.keys(api),version:'1'};
