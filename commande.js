// Commande des livres « Le petit ingénieur » — 2ème trimestre (index.html)
// Boutons [data-commande="7|8|9"] → fenêtre #cmd-modal → table Supabase commandes_livres
// (envoi seulement ; la liste est lue par l'administrateur dans commandes-admin.html).
(function () {

    // Couvertures : si une image ne se charge pas (réseau faible), on réessaie une fois
    document.querySelectorAll(".hm-promo-book img").forEach(function (img) {
        function reessayer() {
            if (!img.dataset.reessai) {
                img.dataset.reessai = "1";
                img.src = img.getAttribute("src").split("?")[0] + "?r=" + Date.now();
            }
        }
        img.addEventListener("error", reessayer);
        if (img.complete && img.naturalWidth === 0) {
            reessayer();
        }
    });

    const modal = document.getElementById("cmd-modal");
    const form = document.getElementById("cmd-form");

    if (!modal || !form) {
        return;
    }

    const merci = document.getElementById("cmd-merci");
    const envoyer = document.getElementById("cmd-envoyer");
    const zoneCode = document.getElementById("cmd-code");
    const copier = document.getElementById("cmd-copier");
    const fieldset = form.querySelector(".cmd-livres");
    const qte = { 7: 0, 8: 0, 9: 0, 1: 0 };
    const t = function (texte) { return window.t ? window.t(texte) : texte; };

    function toast(message, type) {
        if (typeof showToast === "function") {
            showToast(t(message), type);
        } else {
            alert(t(message));
        }
    }

    function afficherQte() {
        [7, 8, 9, 1].forEach(function (n) {
            document.getElementById("cmd-q" + n).textContent = qte[n];
        });
        const livres = qte[7] + qte[8] + qte[9] + qte[1];
        const total = document.getElementById("cmd-total");
        if (total) {
            total.hidden = livres === 0;
            const dt = " " + t("DT");
            total.textContent = t("Total") + " : " + livres + " × 30" + dt + " + 3" + dt + " " + t("livraison") + " = " + (livres * 30 + 3) + dt;
        }
    }

    function ouvrir(niveau) {
        form.hidden = false;
        merci.hidden = true;
        if (niveau && qte[niveau] === 0) {
            qte[niveau] = 1;
        }
        afficherQte();
        modal.classList.add("active");
        document.body.style.overflow = "hidden";
    }

    function fermer() {
        modal.classList.remove("active");
        document.body.style.overflow = "";
    }

    document.querySelectorAll("[data-commande]").forEach(function (bouton) {
        bouton.addEventListener("click", function () {
            ouvrir(bouton.dataset.commande);
        });
    });

    document.getElementById("cmd-fermer").addEventListener("click", fermer);
    document.getElementById("cmd-ok").addEventListener("click", fermer);

    modal.addEventListener("click", function (e) {
        // Après l'envoi, un toucher à côté ne ferme pas : le client doit d'abord garder son code
        if (e.target === modal && merci.hidden) {
            fermer();
        }
    });

    document.addEventListener("keydown", function (e) {
        if (e.key === "Escape" && modal.classList.contains("active")) {
            fermer();
        }
    });

    fieldset.addEventListener("click", function (e) {
        const plus = e.target.closest("[data-plus]");
        const moins = e.target.closest("[data-moins]");
        if (plus) {
            qte[plus.dataset.plus] = Math.min(20, qte[plus.dataset.plus] + 1);
        } else if (moins) {
            qte[moins.dataset.moins] = Math.max(0, qte[moins.dataset.moins] - 1);
        } else {
            return;
        }
        fieldset.classList.remove("cmd-erreur");
        afficherQte();
    });

    form.addEventListener("input", function (e) {
        e.target.classList.remove("cmd-erreur");
    });

    function champ(nom) {
        return form.elements[nom];
    }

    function erreur(nom, message) {
        const el = nom ? champ(nom) : fieldset;
        el.classList.add("cmd-erreur");
        if (nom) {
            el.focus();
        } else {
            fieldset.scrollIntoView({ behavior: "smooth", block: "center" });
        }
        toast(message, "warning");
        return null;
    }

    // Code de suivi : créé ici, car un visiteur n'a pas le droit de relire sa commande dans la base
    function nouveauCode() {
        return Array.from(crypto.getRandomValues(new Uint8Array(4)), function (o) {
            return o.toString(16).padStart(2, "0");
        }).join("").toUpperCase();
    }

    function afficherCode(code) {
        zoneCode.textContent = code;
        copier.textContent = t("📋 Copier");
        const suivi = document.getElementById("suivi-code");
        if (suivi) {
            suivi.value = code;
        }
    }

    copier.addEventListener("click", async function () {
        let copie = false;
        try {
            await navigator.clipboard.writeText(zoneCode.textContent);
            copie = true;
        } catch (err) {
            // Navigateur sans presse-papiers : on sélectionne le code et on essaie l'ancienne méthode
            window.getSelection().selectAllChildren(zoneCode);
            copie = document.execCommand("copy");
        }
        if (copie) {
            copier.textContent = t("✅ Copié");
        } else {
            toast("Copie impossible. Notez le code.", "warning");
        }
    });

    function lire() {

        const v = function (nom) { return (champ(nom).value || "").trim().replace(/\s+/g, " "); };

        if (qte[7] + qte[8] + qte[9] + qte[1] < 1) {
            return erreur(null, "Choisissez au moins un livre.");
        }

        const prenom = v("prenom");
        const nom = v("nom");
        let telephone = v("telephone").replace(/[\s.\-]/g, "");
        const gouvernorat = v("gouvernorat");
        const ville = v("ville");
        const adresse = v("adresse");
        const codePostal = v("code_postal");
        const remarque = v("remarque");

        if (prenom.length < 2) { return erreur("prenom", "Écrivez le prénom."); }
        if (nom.length < 2) { return erreur("nom", "Écrivez le nom."); }

        if (/^00/.test(telephone)) {
            telephone = "+" + telephone.slice(2);
        }
        if (!/^\+?[0-9]{8,15}$/.test(telephone)) {
            return erreur("telephone", "Numéro de téléphone invalide (8 chiffres).");
        }

        if (!gouvernorat) { return erreur("gouvernorat", "Choisissez le gouvernorat."); }
        if (ville.length < 2) { return erreur("ville", "Écrivez la ville."); }
        if (adresse.length < 4) { return erreur("adresse", "Écrivez l'adresse complète."); }
        if (!/^[0-9]{4}$/.test(codePostal)) { return erreur("code_postal", "Code postal invalide (4 chiffres)."); }

        return {
            prenom: prenom,
            nom: nom,
            telephone: telephone,
            gouvernorat: gouvernorat,
            ville: ville,
            adresse: adresse,
            code_postal: codePostal,
            qte_7: qte[7],
            qte_8: qte[8],
            qte_9: qte[9],
            qte_1: qte[1],
            remarque: remarque || null
        };

    }

    // Lien direct depuis l'espace élève : index.html?commande=7 ouvre la fenêtre avec ce livre
    const demande = new URLSearchParams(window.location.search).get("commande");

    if (demande && qte[demande] !== undefined) {
        ouvrir(demande);
    }

    form.addEventListener("submit", async function (e) {

        e.preventDefault();

        const commande = lire();

        if (!commande) {
            return;
        }

        if (!window.supabaseClient) {
            toast("Connexion impossible. Réessayez dans un instant.", "error");
            return;
        }

        commande.code_suivi = nouveauCode();
        envoyer.disabled = true;

        const { error } = await window.supabaseClient.from("commandes_livres").insert(commande);

        envoyer.disabled = false;

        if (error) {
            console.error("Erreur commande livre:", error);
            const message = /Trop de commandes/.test(error.message || "")
                ? error.message
                : "Impossible d'envoyer la commande. Réessayez dans un instant.";
            toast(message, "error");
            return;
        }

        form.reset();
        qte[7] = qte[8] = qte[9] = qte[1] = 0;
        afficherQte();
        form.hidden = true;
        afficherCode(commande.code_suivi);
        merci.hidden = false;

    });

})();
