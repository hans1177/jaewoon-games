import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
const html=readFileSync('web-games/draw-rpg/index.html','utf8');
const script=html.match(/<script>([\s\S]*?)<\/script>/)[1];
assert.match(script,/app\(\);\s*$/);
const G=Function(script.replace(/app\(\);\s*$/,'return engine();'))();
test('스킬 등급과 이름, 장착 규칙',()=>{
 assert.equal(G.S.length,20);
 assert.equal(new Set(G.S.map(s=>s[1])).size,20);
 assert.deepEqual([...new Set(G.S.map(s=>s[0]))],['일반','희귀','레어','에픽','신화','전설']);
 assert.ok(G.valid(G.base,[0,1,2,3]));
 for(const bad of [[0,0,1,2],[0,1,15,18],[0,1,2,20],[0,1,2]])assert.equal(G.valid(G.base,bad),false);
 assert.equal(G.valid([35,35,35,35,35,35],[0,1,2,3]),false);
 assert.equal(G.valid([20,20,15,15,15,14.5],[0,1,2,3]),false);
});
for(let i=0;i<20;i++)test('전투: '+G.S[i][1],()=>{
 const k=[i,...[0,1,2,3,4,5].filter(x=>x!==i).slice(0,3)];
 const b=G.battle('시험',G.base,k);
 assert.equal(b.play(99),false);
 for(let n=0;n<150&&!b.result;n++){
  const available=k.filter(x=>b.available(x));
  assert.ok(b.play(available.includes(i)?i:available[0]??-1));
  for(const a of [b.P,b.E]){
   assert.ok(a.hp>=0&&a.hp<=a.max);
   assert.ok(a.mana>=0&&a.mana<=100);
  }
 }
 assert.ok(['승리','패배','무승부'].includes(b.result));
 assert.equal(b.play(-1),false);
});
test('전투는 유한하고 고등급 조기 사용 불가',()=>{
 const b=G.battle('시험',G.base,[0,1,2,19]);
 assert.equal(b.play(19),false);
 for(let i=0;i<150&&!b.result;i++)assert.ok(b.play(-2));
 assert.ok(b.result);
});
test('그림판 및 입체 전투 인터페이스 연결',()=>{
 for(const id of ['art','upload','stats','skills','stage','start','save','actions','back'])assert.match(html,new RegExp('id="'+id+'"'));
 assert.match(script,/getContext\('webgl'/);
 assert.match(script,/gl\.drawArrays\(gl\.TRIANGLES/);
 assert.match(script,/localStorage\.setItem\('draw-rpg-v1'/);
});
