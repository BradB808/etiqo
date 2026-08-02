import fs from 'fs';
const raw = JSON.parse(fs.readFileSync('Research/countries_master.json','utf8'));
const flagDir = 'build/flag-icons/flags/4x3';
const haveFlags = new Set(fs.readdirSync(flagDir).filter(f=>f.endsWith('.svg')).map(f=>f.replace('.svg','')));

// 45 "deep" tier destinations: highest inbound tourism + business travel + diaspora interest
const DEEP = new Set(['US','GB','FR','DE','IT','ES','JP','CN','KR','IN','TH','VN','ID','SG','MY','PH','AE','SA','TR','EG','MA','ZA','KE','NG','BR','MX','AR','CO','PE','CL','CA','AU','NZ','RU','NL','CH','SE','NO','DK','PT','GR','IE','PL','IL','TW']);
// Extra non-UN destinations travelers actually visit
const EXTRA = new Set(['TW','XK','PS','VA','HK','MO','PR']);

const picked = raw.filter(c => c.unMember === true || EXTRA.has(c.cca2));
const out = picked.map(c => {
  const iso = c.cca2.toLowerCase();
  const cur = Object.entries(c.currencies||{})[0];
  return {
    id: iso,
    cca2: c.cca2, cca3: c.cca3,
    name: c.name.common,
    officialName: c.name.official,
    capital: (c.capital||[])[0] || c.name.common,
    region: c.region, subregion: c.subregion || c.region,
    languages: Object.values(c.languages||{}),
    currencyCode: cur ? cur[0] : '', currencyName: cur ? cur[1].name : '', currencySymbol: cur && cur[1].symbol ? cur[1].symbol : '',
    demonym: c.demonyms?.eng?.m || '',
    emojiFlag: c.flag,
    callingCode: (c.idd?.root||'') + ((c.idd?.suffixes||[])[0]||''),
    tier: DEEP.has(c.cca2) ? 'deep' : 'core',
    hasFlagSvg: haveFlags.has(iso),
    latlng: c.latlng,
  };
}).sort((a,b)=>a.name.localeCompare(b.name));

fs.writeFileSync('Research/manifest.json', JSON.stringify(out,null,2));
const missing = out.filter(c=>!c.hasFlagSvg);
console.log('TOTAL:', out.length, '| deep:', out.filter(c=>c.tier==='deep').length, '| core:', out.filter(c=>c.tier==='core').length);
console.log('MISSING FLAGS:', missing.length, missing.map(c=>c.id+':'+c.name).join(', ')||'none');
const byRegion = {}; out.forEach(c=>byRegion[c.region]=(byRegion[c.region]||0)+1);
console.log('BY REGION:', JSON.stringify(byRegion));
console.log('NO CAPITAL:', out.filter(c=>!c.capital).map(c=>c.name).join(', ')||'none');
console.log('NO LANG:', out.filter(c=>!c.languages.length).map(c=>c.name).join(', ')||'none');
