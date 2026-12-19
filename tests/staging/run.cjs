const {spawnSync}=require('node:child_process'),path=require('node:path');
(async()=>{
 const repo=path.resolve(__dirname,'../..');
 const chromiumPath=process.env.CHROMIUM_PATH||await require('@sparticuz/chromium').executablePath();
 const env={...process.env,NODE_PATH:path.join(__dirname,'node_modules'),CHROMIUM_PATH:chromiumPath};
 const tests=['nv138_pg_test.js','nv35_test.mjs','nv126_request_auth_test.js','nv133_test.js','nv134_unit_test.js','nv134_test.js','nv145_test.js','nv136_browser_test.js','nv138_journey_browser_test.js','nv139_browser_test.js','nv140_browser_test.js','nv143_home_test.js'];
 for(const test of tests){console.log('\n=== '+test+' ===');const r=spawnSync(process.execPath,[path.join('tests',test)],{cwd:repo,env,stdio:'inherit'});if(r.status!==0)throw Error(test+' failed: '+(r.error||r.status));}
 console.log('\nALL LOCAL STAGING SUITES PASSED');
})().catch(e=>{console.error(e);process.exitCode=1});
