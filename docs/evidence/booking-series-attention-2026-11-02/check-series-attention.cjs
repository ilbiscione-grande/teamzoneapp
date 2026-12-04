const fs=require('node:fs'),path=require('node:path'),{createRequire}=require('node:module'),assert=require('node:assert/strict');
const base=path.join(__dirname,'audit-series-attention-deploy/webtools'),req=createRequire(path.join(base,'package.json')),swc=req('next/dist/build/swc');
for(const ext of ['.ts','.tsx'])require.extensions[ext]=(module,file)=>module._compile(swc.transformSync(fs.readFileSync(file,'utf8'),{filename:file,jsc:{parser:{syntax:'typescript',tsx:ext==='.tsx'},transform:{react:{runtime:'automatic'}},target:'es2022'},module:{type:'commonjs'}}).code,file);
const React=req('react'),{renderToStaticMarkup}=req('react-dom/server'),{SeriesAttentionSummary}=require(path.join(base,'components/booking/series-attention.tsx'));
const plan=(i,extra={})=>({id:`plan-${i}`,anchor_booking_id:`booking-${i}`,title:`Serie ${i}`,state:'active',last_error:null,configuration:{first_day:'2030-01-01',ends_on:'2030-12-31',resources:[{resource_id:'pitch',resource_name:'Konstgräset'}]},slots:[{state:'blocked'}],...extra});
const defaults={plans:[],resources:[],loading:false,error:'',onRefresh:()=>{},onOpen:()=>{}};
const render=(extra={})=>renderToStaticMarkup(React.createElement(SeriesAttentionSummary,{...defaults,...extra}));
const html=render({plans:[plan(1),plan(2),plan(3),plan(4),plan(5,{state:'paused',slots:[]}),plan(6,{slots:[]})]});
assert.ok(html.includes('4 serier behöver ses över'));assert.equal((html.match(/Granska serien<\/button>/g)||[]).length,3);assert.ok(html.includes('Visar tre av 4'));assert.ok(!html.includes('Serie 5'));assert.ok(!html.includes('Serie 6'));
const failed=render({error:'Tillfälligt fel'});assert.ok(failed.includes('role="alert"'));assert.ok(!failed.includes('Inga serier behöver'));
const loading=render({loading:true,plans:null});assert.ok(loading.includes('Kontrollerar framtida'));assert.ok(!loading.includes('Inga serier behöver'));
assert.ok(render().includes('Inga serier behöver ses över just nu'));
assert.ok(render({plans:[plan(1,{state:'paused',last_error:'resource_busy',slots:[]})]}).includes('Automatiken är pausad'));
let target;const tree=SeriesAttentionSummary({...defaults,plans:[plan(1)],onOpen:id=>target=id});
function visit(node){if(Array.isArray(node))return node.forEach(visit);if(!node||typeof node!=='object')return;if(node.props?.['aria-label']==='Granska serien Serie 1')node.props.onClick();visit(node.props?.children);}
visit(tree);assert.equal(target,'booking-1');
console.log('PASS: attention selection, limit, paused/healthy exclusion, error/loading fail closed, empty state and correct booking target.');
