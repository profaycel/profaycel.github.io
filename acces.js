// Accès des personnes déjà inscrites (index.html et register.html).
// - Quelqu'un de connecté (ou qui s'est déjà connecté sur cet appareil) ne voit plus le bloc « التسجيل » de l'accueil
//   (« Mon espace » reste dans la barre du haut).
// - register.html : une personne déjà connectée est envoyée directement dans son espace.
// La session Supabase est gardée dans le navigateur (persistSession) : pas besoin de se reconnecter à chaque visite.
(function () {

    const CLE = "profaycel_deja_inscrit";

    function dejaInscrit() {
        try { return localStorage.getItem(CLE) === "1"; } catch (e) { return false; }
    }

    function memoriser() {
        try { localStorage.setItem(CLE, "1"); } catch (e) { /* stockage indisponible : sans importance */ }
    }

    function pageEspace(session) {
        const role = session.user.user_metadata.role;
        return role === "admin" ? "admin.html" : (role === "parent" ? "parent.html" : "eleve.html");
    }

    // Déjà inscrit (17/12/2026) : le gros bloc rouge (« التسجيل » / « فضائي ») disparaît de l'accueil ;
    // l'annonce des nouveaux livres reste en haut et « Mon espace » reste dans la barre du haut.
    function cacherInscription() {

        const section = document.querySelector(".hm-inscrire");

        if (section) {
            section.remove();
        }

    }

    function demarrer() {

        if (!window.supabaseClient) {
            setTimeout(demarrer, 200);
            return;
        }

        window.supabaseClient.auth.getSession().then(function (resultat) {

            const session = resultat.data.session;
            const page = window.location.pathname.split("/").pop();

            if (session) {
                memoriser();
            }

            if (page === "register.html" && session) {
                window.location.replace(pageEspace(session));
                return;
            }

            if (page === "" || page === "index.html") {
                if (session || dejaInscrit()) {
                    cacherInscription();
                }
            }

        });

    }

    demarrer();

})();
