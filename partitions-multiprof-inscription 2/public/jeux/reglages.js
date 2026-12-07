/* Réglages des jeux choisis par le professeur.
   A placer dans public/jeux/reglages.js et charger avec <script src="reglages.js"></script>.
   Utilisation dans un jeu :  const R = await window.REGLAGES_JEUX;
   Une clé absente = le jeu garde son comportement normal. */
(function () {
  var SUPABASE = location.origin + '/supabase';
  var KEY = 'sb_publishable_XItS7dUgipjqtanXVrrh2w_gY3dGq4R';

  var params = new URLSearchParams(location.search);
  var code = params.get('eleve');
  if (!code) { try { code = sessionStorage.getItem('partitionStudentCode'); } catch (e) {} }

  function teacherToken() {
    try {
      for (var i = 0; i < localStorage.length; i++) {
        var k = localStorage.key(i);
        if (/^sb-.*-auth-token$/.test(k)) {
          var v = JSON.parse(localStorage.getItem(k));
          var t = v && (v.access_token || (v.currentSession && v.currentSession.access_token));
          if (t) return t;
        }
      }
    } catch (e) {}
    return null;
  }

  function ask(withToken) {
    var headers = { apikey: KEY, 'content-type': 'application/json' };
    var t = withToken && teacherToken();
    if (t) headers.Authorization = 'Bearer ' + t;
    return fetch(SUPABASE + '/rest/v1/rpc/game_settings_for', {
      method: 'POST', headers: headers, body: JSON.stringify({ p_code: code || null })
    });
  }

  window.REGLAGES_JEUX = (async function () {
    try {
      var r = await ask(!code);
      if (!r.ok && !code) r = await ask(false); // session prof expirée
      if (!r.ok) return {};
      return (await r.json()) || {};
    } catch (e) { return {}; }
  })();

  /* Notes de la guitare (écriture en clé de sol), du mi grave au mi aigu case 12 */
  var NATURELLES = ['E3','F3','G3','A3','B3','C4','D4','E4','F4','G4','A4','B4','C5','D5','E5','F5','G5','A5','B5','C6','D6','E6'];
  var FR = { C: 'do', D: 'ré', E: 'mi', F: 'fa', G: 'sol', A: 'la', B: 'si' };

  /* Liste des notes autorisées entre noteMin et noteMax (valeurs par défaut si non réglées) */
  window.notesAutorisees = function (R, defMin, defMax) {
    var a = NATURELLES.indexOf((R && R.noteMin) || defMin || 'E4');
    var b = NATURELLES.indexOf((R && R.noteMax) || defMax || 'F5');
    if (a < 0) a = 0; if (b < 0) b = NATURELLES.length - 1;
    return NATURELLES.slice(Math.min(a, b), Math.max(a, b) + 1);
  };

  /* Nom affiché d'une note ('C4' ou 'C#4') selon le réglage Do Ré Mi / C D E */
  window.nomNote = function (R, note) {
    var l = note[0], alt = note.length > 2 && note[1] === '#' ? '♯' : (note.length > 2 && note[1] === 'b' ? '♭' : '');
    var fr = FR[l] + alt, en = l + alt;
    var n = (R && R.notation) || 'fr';
    return n === 'en' ? en : n === 'both' ? fr + ' / ' + en : fr;
  };
})();
