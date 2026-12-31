// Cloudflare Workers Free — server-only Firebase credential and ID-token helpers.
// Secrets must be configured in Cloudflare, NEVER in GitHub or the browser.
const base64url=v=>btoa(String.fromCharCode(...new Uint8Array(v))).replace(/\+/g,'-').replace(/\//g,'_').replace(/=+$/,'');
const unbase64url=v=>Uint8Array.from(atob(v.replace(/-/g,'+').replace(/_/g,'/')+'='.repeat((4-v.length%4)%4)),c=>c.charCodeAt(0));
const utf8=new TextEncoder();
const parseSegment=s=>JSON.parse(new TextDecoder().decode(unbase64url(s)));
const tokenEndpoint='https://oauth2.googleapis.com/token';
const googleKeys='https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';
let keyCache=null,oauthCache=null;
export async function verifyIdToken(raw,project,fetcher=fetch,now=Date.now()){
  if(typeof raw!=='string'||raw.length>15000)throw Error('Token Google tidak valid.');
  const pieces=raw.split('.');
  if(pieces.length!==3)throw Error('Token Google tidak valid.');
  let header,payload;
  try{header=parseSegment(pieces[0]);payload=parseSegment(pieces[1]);}
  catch{throw Error('Token Google tidak valid.')}
  if(header.alg!=='RS256'||!header.kid||typeof header.kid!=='string')
    throw Error('Format token Google tidak didukung.');
  if(payload.aud!==project||payload.iss!=='https://securetoken.google.com/'+project||
     typeof payload.sub!=='string'||payload.sub.length<6||payload.sub.length>128||
     !Number.isFinite(payload.iat)||!Number.isFinite(payload.exp)||
     payload.iat>Math.floor(now/1000)+60||payload.exp<=Math.floor(now/1000)||
     payload.firebase?.sign_in_provider!=='google.com'||
     payload.email_verified!==true||typeof payload.email!=='string'||!payload.email)
    throw Error('Token Google tidak memiliki izin Smart Laundry.');
  if(!keyCache||keyCache.until<now||!keyCache.keys.some(k=>k.kid===header.kid)){
    const resp=await fetcher(googleKeys,{headers:{'Accept':'application/json'}});
    if(!resp.ok)throw Error('Sertifikat Google tidak tersedia.');
    const body=await resp.json();
    if(!Array.isArray(body.keys))throw Error('Sertifikat Google rusak.');
    keyCache={keys:body.keys,until:now+300000};
  }
  const key=keyCache.keys.find(k=>k.kid===header.kid&&k.kty==='RSA'&&(!k.alg||k.alg==='RS256'));
  if(!key)throw Error('Sertifikat token tidak dikenal.');
  const imported=await crypto.subtle.importKey('jwk',key,
    {name:'RSASSA-PKCS1-v1_5',hash:'SHA-256'},false,['verify']);
  const verified=await crypto.subtle.verify('RSASSA-PKCS1-v1_5',imported,
    unbase64url(pieces[2]),utf8.encode(pieces[0]+'.'+pieces[1]));
  if(!verified)throw Error('Tanda tangan token Google tidak sah.');
  return {uid:payload.sub,email:payload.email};
}
export async function serviceAccessToken(secret,fetcher=fetch,now=Date.now()){
  if(oauthCache&&oauthCache.until>now+120000)return oauthCache.access;
  let credential;
  try{credential=JSON.parse(secret)}catch{throw Error('Service account secret tidak valid.')}
  if(!credential?.client_email||!credential.private_key||credential.project_id!=='smartlaundry-5c0cd')
    throw Error('Service account tidak sesuai dengan proyek Smart Laundry.');
  const privateBytes=Uint8Array.from(atob(credential.private_key.replace(/-----BEGIN PRIVATE KEY-----|-----END PRIVATE KEY-----|\s+/g,'')),c=>c.charCodeAt(0));
  const key=await crypto.subtle.importKey('pkcs8',privateBytes,
    {name:'RSASSA-PKCS1-v1_5',hash:'SHA-256'},false,['sign']);
  const issued=Math.floor(now/1000);
  const header=base64url(utf8.encode(JSON.stringify({alg:'RS256',typ:'JWT'})));
  const payload=base64url(utf8.encode(JSON.stringify({
    iss:credential.client_email,
    scope:'https://www.googleapis.com/auth/firebase.database https://www.googleapis.com/auth/userinfo.email',
    aud:tokenEndpoint,iat:issued,exp:issued+3500
  })));
  const signing=header+'.'+payload;
  const signature=base64url(await crypto.subtle.sign('RSASSA-PKCS1-v1_5',key,utf8.encode(signing)));
  const response=await fetcher(tokenEndpoint,{method:'POST',
    headers:{'Content-Type':'application/x-www-form-urlencoded'},
    body:new URLSearchParams({grant_type:'urn:ietf:params:oauth:grant-type:jwt-bearer',assertion:signing+'.'+signature}).toString()});
  if(!response.ok)throw Error('Service account tidak dapat memperoleh token server.');
  const data=await response.json();
  if(typeof data.access_token!=='string'||!data.access_token)throw Error('OAuth server tidak mengembalikan token.');
  oauthCache={access:data.access_token,until:now+(Math.min(data.expires_in||3000,3500)*1000)};
  return oauthCache.access;
}
export function resetCachesForTest(){keyCache=null;oauthCache=null;}
