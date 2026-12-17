// Espace élève (eleve.html) : carte « nouveau livre du 2ème trimestre » avec la couverture du niveau de l'élève.
// Le bouton ouvre la fenêtre de commande de l'accueil (index.html?commande=N, voir commande.js).
// Niveau lu dans #eleve-classe (rempli par script.js) ; rien pour 1 ثانوي (pas de livre).
(function () {

    const carte = document.getElementById("promo-livre");
    const classe = document.getElementById("eleve-classe");

    if (!carte || !classe) {
        return;
    }

    function afficher() {

        const m = (classe.textContent || "").match(/([789])\s*(أساسي|ème|e\b)/);

        if (!m) {
            carte.hidden = true;
            return;
        }

        const n = m[1];
        carte.querySelector("img").src = "img/livre-t2-" + n + ".webp";
        carte.querySelector("a").href = "index.html?commande=" + n + "#livres-t2";
        carte.hidden = false;

    }

    new MutationObserver(afficher).observe(classe, { childList: true, characterData: true, subtree: true });
    afficher();

})();
