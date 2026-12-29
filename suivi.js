// Suivi d'une commande de livre par code (index.html, section #suivi)
// Le code (8 caractères) est envoyé au client par WhatsApp depuis commandes-admin.html.
// Fonction Supabase suivi_commande(code) : ne renvoie que le statut, la date et les quantités.
(function () {

    const form = document.getElementById("suivi-form");

    if (!form) {
        return;
    }

    const champ = document.getElementById("suivi-code");
    const bouton = document.getElementById("suivi-btn");
    const zone = document.getElementById("suivi-resultat");
    const t = function (texte) { return window.t ? window.t(texte) : texte; };

    const ETAPES = [
        ["nouvelle", "Pas encore étudiée"],
        ["etudiee", "Votre dossier a été étudié"],
        ["confirmee", "Commande confirmée"],
        ["envoyee", "Livre envoyé"],
        ["arrivee", "Livre arrivé au bureau de poste"],
        ["livree", "Livre récupéré"]
    ];
    const LIVRES = { 7: "7ème année de base", 8: "8ème année de base", 9: "9ème année de base", 1: "1ère année secondaire" };

    function client() {
        return new Promise(function (resolve) {
            let essais = 0;
            (function attendre() {
                if (window.supabaseClient || essais++ > 100) {
                    resolve(window.supabaseClient);
                } else {
                    setTimeout(attendre, 100);
                }
            })();
        });
    }

    function message(texte, classe) {
        zone.hidden = false;
        zone.className = "hm-suivi-resultat " + (classe || "");
        zone.textContent = t(texte);
    }

    function afficher(r) {
        zone.hidden = false;
        zone.className = "hm-suivi-resultat";
        zone.textContent = "";

        const date = document.createElement("p");
        date.className = "hm-suivi-date";
        date.textContent = t("Commande du") + " " + r.date;
        zone.appendChild(date);

        const livres = document.createElement("p");
        livres.className = "hm-suivi-livres";
        livres.textContent = [7, 8, 9, 1].filter(function (n) { return r["qte_" + n] > 0; })
            .map(function (n) { return "📚 " + t(LIVRES[n]) + " × " + r["qte_" + n]; }).join(" · ");
        zone.appendChild(livres);

        if (r.statut === "annulee" || r.statut === "non_recue") {
            const p = document.createElement("p");
            p.className = "hm-suivi-alerte";
            p.textContent = t(r.statut === "annulee"
                ? "Cette commande a été annulée."
                : "Le livre n'a pas encore été reçu. Le professeur vous contactera.");
            zone.appendChild(p);
            return;
        }

        if (r.statut === "injoignable") {
            const p = document.createElement("p");
            p.className = "hm-suivi-alerte";
            p.textContent = t("Nous avons essayé de vous appeler sans réponse. Le professeur vous rappellera.");
            zone.appendChild(p);
        }

        const rang = r.statut === "injoignable" ? 1 : ETAPES.findIndex(function (e) { return e[0] === r.statut; });
        const ol = document.createElement("ol");
        ol.className = "hm-suivi-etapes";
        ETAPES.forEach(function (e, i) {
            const li = document.createElement("li");
            // Étape atteinte = verte avec ✓ (sauf « pas encore étudiée », qui reste en attente)
            li.className = i < rang || (i === rang && rang > 0) ? "fait" : i === rang ? "actuel" : "";
            if (i === rang && rang > 0) {
                li.classList.add("dernier");
            }
            li.textContent = t(i === 0 && rang > 0 ? "Commande reçue" : e[1]);
            ol.appendChild(li);
        });
        zone.appendChild(ol);
    }

    async function chercher(code) {
        code = String(code || "").trim().toUpperCase();
        champ.value = code;
        if (!/^[0-9A-F]{8}$/.test(code)) {
            message("Le code contient 8 caractères (chiffres et lettres A à F).", "erreur");
            return;
        }
        bouton.disabled = true;
        message("Recherche…");
        try {
            const sb = await client();
            if (!sb) {
                throw new Error("Supabase indisponible");
            }
            const { data, error } = await sb.rpc("suivi_commande", { p_code: code });
            if (error) {
                throw error;
            }
            if (!data) {
                message("Aucune commande avec ce code. Vérifiez le code reçu.", "erreur");
            } else {
                afficher(data);
            }
        } catch (err) {
            console.error(err);
            message("Erreur de connexion. Réessayez.", "erreur");
        } finally {
            bouton.disabled = false;
        }
    }

    form.addEventListener("submit", function (e) {
        e.preventDefault();
        chercher(champ.value);
    });

    const code = new URLSearchParams(location.search).get("suivi");
    if (code) {
        chercher(code);
        setTimeout(function () {
            document.getElementById("suivi").scrollIntoView({ behavior: "smooth", block: "center" });
        }, 400);
    }

})();
