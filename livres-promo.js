// Espace élève (eleve.html) : carte « nouveau livre du 2ème trimestre » avec la couverture du niveau de l'élève.
// Le bouton ouvre la fenêtre de commande de l'accueil (index.html?commande=N, voir commande.js).
// Niveau lu dans #eleve-classe (rempli par script.js) ; 7, 8, 9 أساسي ou 1 ثانوي.
(function () {

    const carte = document.getElementById("promo-livre");
    const classe = document.getElementById("eleve-classe");

    if (!carte || !classe) {
        return;
    }

    function afficher() {

        const texte = classe.textContent || "";
        const m = texte.match(/([789])\s*(أساسي|ème|e\b)/);
        const n = m ? m[1] : (/ثانوي|secondaire/.test(texte) ? "1" : null);

        if (!n) {
            carte.hidden = true;
            return;
        }

        carte.querySelector("img").src = "img/livre-t2-" + n + ".webp";
        carte.querySelector("a").href = "index.html?commande=" + n + "#livres-t2";
        carte.hidden = false;

    }

    new MutationObserver(afficher).observe(classe, { childList: true, characterData: true, subtree: true });
    afficher();

})();
