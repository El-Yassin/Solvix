// PostgreSQL WASM integration tests of the complete setup, not mocked SQL.
// npm install --no-save @electric-sql/pglite@0.6.3 (in dedicated test runtime).
const fs=require('node:fs'),path=require('node:path');const {PGlite}=require('@electric-sql/pglite');const {pgcrypto}=require('@electric-sql/pglite/contrib/pgcrypto');
const root=path.join(__dirname,'..');
(async()=>{const db=new PGlite({extensions:{pgcrypto}});try{await db.waitReady;console.log((await db.query('select version()')).rows[0].version);for(const p of ['tests/supabase_stub.sql','solvix_setup.sql','migrations/095_trial_pool.sql','migrations/096_trial_upgrade.sql','tests/nv136_138.sql','tests/nv138_local_acceptance.sql']){await db.exec(fs.readFileSync(path.join(root,p),'utf8'));console.log('PASS '+p)}}finally{await db.close()}})().catch(e=>{console.error(e.message,e.code,e.where||'');process.exitCode=1});
