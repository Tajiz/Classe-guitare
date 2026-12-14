/* Bouton « Générateur d'accords » affiché sur toutes les pages (espace élève et jeux)
   pour les élèves à qui le professeur l'a donné, et pour les professeurs connectés. */
(function () {
  var URL_GEN = 'https://tajiz.github.io/generateur-accords/';
  var SUPABASE = location.origin + '/supabase';
  var KEY = 'sb_publishable_XItS7dUgipjqtanXVrrh2w_gY3dGq4R';

  function code() { try { return sessionStorage.getItem('partitionStudentCode'); } catch (e) { return null; } }
  function teacherLogged() {
    try { for (var i = 0; i < localStorage.length; i++) if (/^sb-.*-auth-token$/.test(localStorage.key(i))) return true; } catch (e) {}
    return false;
  }
  function show(on) {
    var b = document.getElementById('btn-gen-accords');
    if (!on) { if (b) b.remove(); return; }
    if (b) return;
    var st = document.getElementById('btn-gen-accords-style');
    if (!st) {
      st = document.createElement('style'); st.id = 'btn-gen-accords-style';
      st.textContent = '#btn-gen-accords{position:fixed;left:14px;bottom:14px;z-index:60;display:flex;align-items:center;gap:8px;padding:11px 16px;border-radius:999px;' +
        'font:600 14px Inter,system-ui,sans-serif;text-decoration:none;color:#04283a;background:linear-gradient(135deg,#37F0CC,#1AA7E8);' +
        'box-shadow:0 6px 0 #0B7AAB,0 14px 28px -10px rgba(26,167,232,.7);transition:transform .2s}#btn-gen-accords:hover{transform:translateY(-3px)}' +
        '@media(max-width:560px){#btn-gen-accords{left:10px;bottom:10px;padding:9px 13px;font-size:13px}}@media print{#btn-gen-accords{display:none}}';
      document.head.appendChild(st);
    }
    b = document.createElement('a'); b.id = 'btn-gen-accords'; b.href = URL_GEN; b.target = '_blank'; b.rel = 'noopener';
    b.innerHTML = '🎸 <span>Générateur d’accords</span>';
    document.body.appendChild(b);
  }
  function refresh() {
    var c = code();
    if (!c) { show(teacherLogged()); return; }
    fetch(SUPABASE + '/rest/v1/rpc/student_tools', {
      method: 'POST', headers: { apikey: KEY, 'content-type': 'application/json' }, body: JSON.stringify({ p_code: c })
    }).then(function (r) { return r.ok ? r.json() : null; })
      .then(function (d) { show(!!(d && d.chordGen)); })
      .catch(function () { show(false); });
  }
  window.outilsEleve = { refresh: refresh };
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', refresh); else refresh();
})();
