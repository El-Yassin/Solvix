<script id="nv-nv63">
/* NV63 — the «closed room» path could empty an asset that was already sent: a closed-room record (submitted, no type) opened in
   the asset form became a real asset in a closed room, and saving its location again ran the closed-room reset (type_id null)
   → the server refused it («submitted inventory cannot be reverted to a draft») and the phone kept the change pending forever.
   1) vLocation: the closed-room reset runs only for a record that is not yet a sent asset (field.js);
   2) vAsset: a closed-room record never receives an asset — a new draft is opened in the same building and the location is asked;
   3) fix63(): before every sync, a local record whose last server copy is a sent asset but which lost its type / sent time
      locally is restored from that server copy (Cloud.snap), so the upload goes through again. */
function fix63(){if(!window.Cloud||!Cloud.on||!Cloud.snap||!Cloud.snap.collections)return 0;let n=0;
  for(const c of S.collections){const raw=Cloud.snap.collections[c.id];if(raw===undefined)continue;let b;try{b=JSON.parse(raw)}catch(e){continue}
    if(b.submitted_at&&b.type_id&&(!c.type_id||!c.submitted_at)){for(const k of Object.keys(b))if(k!=='id')c[k]=b[k];n++}}
  if(n){save('collections');try{toast(tx(`أُعيد ${n} أصل إلى آخر نسخة مُرسلة (لا يمكن تحويل أصل مُرسل إلى غرفة مغلقة).`,`${n} asset(s) restored to the last sent copy (a sent asset cannot become a closed room).`),7000)}catch(e){}}
  return n}
{const _sync63=Cloud.sync;Cloud.sync=function(){try{fix63()}catch(e){console.warn(e)}return _sync63.apply(this,arguments)}}
{const _vAsset63=vAsset;vAsset=function(){const c=curColl(),e=curEmp();
  if(c&&e&&!c.type_id&&isClosedRoom(c.room_name_id)){
    if(!c.submitted_at)return go('#location');
    let d=S.collections.find(x=>x.employee_id===e.id&&x.school_id===c.school_id&&!x.submitted_at);
    if(!d){d=newCollection(e.id,c.school_id,c.school_image);S.collections.push(d);save('collections')}
    setSess({coll:d.id});toast(tx('الغرفة المغلقة لا تُسجَّل فيها أصول — اختر غرفة الأصل الجديد.','A closed room has no assets — choose the room of the new asset.'),5000);return go('#location')}
  return _vAsset63.apply(this,arguments)}}
</script>
