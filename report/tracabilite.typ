// ==================================================================
// Traçabilité risque → mesure → test
//
// Risques, mesures (plan de traitement) et tests sont décrits une seule
// fois, dans data/*.yaml. Ce fichier les lit, vérifie qu'ils se citent
// correctement, et fournit les tableaux du rapport :
//   #matrice-risques()          mission 1
//   #plan-traitement()          mission 1
//   #tests-flux(3)              tests de flux (Depuis, Vers, Flux), mission 3
//   #tests-mission(4)           tests d'une mission (Test, Attendu, Résultat)
//   #cahier-recette()           tous les tests, mission 8
//   #matrice-tracabilite()      risque → mesures → tests → statut, mission 8
//   #avancement                 compteurs pour la synthèse
//
// Une référence inconnue (risque, mesure) ou un identifiant en double
// arrête la compilation. Avec --input strict=true (rendu final), une mesure
// sans test réussi l'arrête aussi.
// ==================================================================
#import "macros.typ": *

#let risques = yaml("data/risques.yaml")
#let mesures = yaml("data/mesures.yaml")
#let tests   = yaml("data/tests.yaml")

#let statuts = (
  "ok":        [OK],
  "a-prouver": [fait, preuve à joindre],
  "a-faire":   [à faire],
  "ko":        [*Échec*],
)
#let statuts-texte = (
  "ok": "OK", "a-prouver": "fait, preuve à joindre", "a-faire": "à faire", "ko": "en échec",
)

// Texte des fichiers de données : balisage Typst (`code`, _italique_, #partage)
#let balisage(texte) = eval(str(texte), mode: "markup", scope: (partage: partage))

#let numero(test) = int(test.id.slice(1))
#let nom-test(test) = [M#test.mission~#test.id]


// ------------------------------------------------------------------
// Contrôles de cohérence
// ------------------------------------------------------------------
#let doublons(cles) = cles.filter(c => cles.filter(d => d == c).len() > 1).dedup()

#let ids-risques = risques.map(r => r.id)
#let ids-mesures = mesures.map(m => m.id)

#{
  let erreurs = ()
  for c in doublons(ids-risques) { erreurs.push("risque " + c + " en double") }
  for c in doublons(ids-mesures) { erreurs.push("mesure " + str(c) + " en double") }
  for c in doublons(tests.map(t => str(t.mission) + "/" + t.id)) {
    erreurs.push("test " + c + " en double")
  }
  for m in mesures {
    for r in m.risques {
      if r not in ids-risques { erreurs.push("mesure " + str(m.id) + " : risque inconnu " + r) }
    }
  }
  for r in ids-risques {
    if mesures.all(m => r not in m.risques) { erreurs.push(r + " : aucune mesure") }
  }
  for t in tests {
    let nom = "test M" + str(t.mission) + " " + t.id
    if t.statut not in statuts { erreurs.push(nom + " : statut inconnu " + t.statut) }
    for m in t.mesures {
      if m not in ids-mesures { erreurs.push(nom + " : mesure inconnue " + str(m)) }
    }
  }
  if erreurs.len() > 0 {
    panic("données de traçabilité incohérentes :\n" + erreurs.map(e => "  - " + e).join("\n"))
  }

  // Mode strict (mise run report:check) : chaque mesure a au moins un test réussi
  if sys.inputs.at("strict", default: "false") == "true" {
    let a-tester = mesures.filter(m => not m.at("acceptee", default: false))
    let manquantes = a-tester.filter(m => not tests.any(t => m.id in t.mesures and t.statut == "ok"))
    if manquantes.len() > 0 {
      let ligne(m) = {
        let ts = tests.filter(t => m.id in t.mesures)
        let detail = if ts.len() == 0 { "aucun test prévu" } else {
          ts.map(t => "M" + str(t.mission) + " " + t.id + " " + statuts-texte.at(t.statut)).join(" ; ")
        }
        "  - mesure " + str(m.id) + " (" + m.risques.join(", ") + ") : " + detail
      }
      panic(
        str(manquantes.len()) + " mesures sur " + str(a-tester.len())
          + " n'ont encore aucun test réussi :\n"
          + manquantes.map(ligne).join("\n")
      )
    }
  }
}


// ------------------------------------------------------------------
// Calculs
// ------------------------------------------------------------------
// Niveau d'après V × I : faible 1-2, moyen 3-4, élevé 6-8, critique 9 et plus
#let niveau(r) = {
  let s = r.v * r.i
  if s >= 9 { critique } else if s >= 6 { eleve } else if s >= 3 { moyen } else { faible }
}

#let mesures-du-risque(id) = mesures.filter(m => id in m.risques)
#let tests-de-la-mesure(id) = tests.filter(t => id in t.mesures)
#let risques-du-test(t) = (
  mesures.filter(m => m.id in t.mesures).map(m => m.risques).flatten().dedup()
)

#let resultat(t) = {
  statuts.at(t.statut)
  if "note" in t { [ : ] + balisage(t.note) }
}

#let triés(liste) = liste.sorted(key: t => (t.mission, numero(t)))

#let avancement = (
  tests: tests.len(),
  reussis: tests.filter(t => t.statut == "ok").len(),
  a-prouver: tests.filter(t => t.statut == "a-prouver").len(),
  echecs: tests.filter(t => t.statut == "ko").len(),
  mesures: mesures.filter(m => not m.at("acceptee", default: false)).len(),
  mesures-validees: mesures.filter(m => tests.any(t => m.id in t.mesures and t.statut == "ok")).len(),
  sans-mesure: tests.filter(t => t.mesures.len() == 0).len(),
)


// ------------------------------------------------------------------
// Synthèses visuelles (carte des risques et barre d'avancement)
// ------------------------------------------------------------------
#let carte-risques() = {
  let fond-case(v, i) = {
    let s = v * i
    if s >= 9 { risque-critique } else if s >= 6 { risque-eleve } else if s >= 3 { risque-moyen } else { risque-faible }
  }
  let classe-case(v, i) = {
    let s = v * i
    if s >= 9 { "vv-critique" } else if s >= 6 { "vv-eleve" } else if s >= 3 { "vv-moyen" } else { "vv-faible" }
  }
  let nb(pred) = risques.filter(pred).len()
  let critiques = nb(r => r.v * r.i >= 9)
  let eleves    = nb(r => r.v * r.i >= 6 and r.v * r.i < 9)
  let moyens    = nb(r => r.v * r.i >= 3 and r.v * r.i < 6)
  let faibles   = nb(r => r.v * r.i < 3)
  let libelles-v = ("4": [4 — Quasi certain], "3": [3 — Probable], "2": [2 — Possible], "1": [1 — Rare])

  let lignes = ()
  for v in (4, 3, 2, 1) {
    lignes.push(table.cell(align: left + horizon)[*#libelles-v.at(str(v))*])
    for i in (1, 2, 3, 4) {
      let ids = risques.filter(r => r.v == v and r.i == i).map(r => r.id)
      let contenu = if ids.len() == 0 [—] else [*#ids.join(", ")*]
      lignes.push(table.cell(
        fill: fond-case(v, i),
        align: center + horizon,
        badge-html("vv-heatmap " + classe-case(v, i), contenu),
      ))
    }
  }

  context if target() == "html" {
    html.elem("div", attrs: (class: "vv-risk-map"), {
      table(
        columns: (3.2cm, 1fr, 1fr, 1fr, 1fr),
        table.header(
          [*Vraisemblance \\ Impact*],
          [*1 — Mineur*], [*2 — Modéré*], [*3 — Grave*], [*4 — Critique*],
        ),
        ..lignes,
      )
      html.elem("div", attrs: (class: "vv-risk-legend"), {
        html.elem("span", attrs: (class: "vv-badge vv-critique"), [*#critiques critiques*])
        html.elem("span", attrs: (class: "vv-badge vv-eleve"), [*#eleves élevés*])
        html.elem("span", attrs: (class: "vv-badge vv-moyen"), [*#moyens moyens*])
        html.elem("span", attrs: (class: "vv-badge vv-faible"), [*#faibles faible*])
      })
    })
  } else {
    block(breakable: false, {
      set text(size: petit)
      table(
        columns: (3.2cm, 1fr, 1fr, 1fr, 1fr),
        inset: 6pt,
        stroke: 0.4pt + charte.gris,
        align: center + horizon,
        table.header(
          [*Vraisemblance \\ Impact*],
          [*1 — Mineur*], [*2 — Modéré*], [*3 — Grave*], [*4 — Critique*],
        ),
        ..lignes,
      )
      v(0.3em)
      align(center, text(size: tres-petit)[
        #box(fill: risque-critique, inset: (x: 5pt, y: 2pt), radius: 2pt)[*#critiques critiques*] #h(0.6em)
        #box(fill: risque-eleve, inset: (x: 5pt, y: 2pt), radius: 2pt)[*#eleves élevés*] #h(0.6em)
        #box(fill: risque-moyen, inset: (x: 5pt, y: 2pt), radius: 2pt)[*#moyens moyens*] #h(0.6em)
        #box(fill: risque-faible, inset: (x: 5pt, y: 2pt), radius: 2pt)[*#faibles faible*]
      ])
    })
  }
}

#let barre-avancement(mission: none) = {
  let selection = if mission == none { tests } else { tests.filter(t => t.mission == mission) }
  let total     = selection.len()
  let ok        = selection.filter(t => t.statut == "ok").len()
  let a-prouver = selection.filter(t => t.statut == "a-prouver").len()
  let a-faire   = selection.filter(t => t.statut == "a-faire").len()
  let ko        = selection.filter(t => t.statut == "ko").len()

  let segments = (
    (ok,        rgb("#2E7D32")),
    (a-prouver, rgb("#E08A00")),
    (ko,        rgb("#B3261E")),
    (a-faire,   rgb("#CFD8DC")),
  ).filter(((n, _)) => n > 0)

  context if target() == "html" {
    html.elem("div", attrs: (class: "vv-progress"), {
      if total > 0 {
        html.elem("div", attrs: (class: "vv-progress-bar"), {
          if ok > 0 { html.elem("span", attrs: (class: "vv-seg-ok", style: "flex: " + str(ok))) }
          if a-prouver > 0 { html.elem("span", attrs: (class: "vv-seg-prouver", style: "flex: " + str(a-prouver))) }
          if ko > 0 { html.elem("span", attrs: (class: "vv-seg-ko", style: "flex: " + str(ko))) }
          if a-faire > 0 { html.elem("span", attrs: (class: "vv-seg-faire", style: "flex: " + str(a-faire))) }
        })
      }
      html.elem("p", attrs: (class: "vv-progress-label"), [
        *#ok / #total* réussis · #a-prouver à prouver · #a-faire à faire · #ko en échec
      ])
    })
  } else {
    block(breakable: false, {
      if total > 0 {
        grid(
          columns: segments.map(((n, _)) => (n * 1fr)),
          ..segments.map(((_, couleur)) => rect(width: 100%, height: 7pt, fill: couleur, stroke: none)),
        )
        v(0.25em)
      }
      text(size: tres-petit, fill: charte.gris)[
        *#ok / #total* réussis · #a-prouver à prouver · #a-faire à faire · #ko en échec
      ]
    })
  }
}

// ------------------------------------------------------------------
// Tableaux
// ------------------------------------------------------------------
#let matrice-risques() = tableau(
  (auto, auto, 1.6cm, 1fr, auto, auto, auto, auto),
  ([ID], [Menace], [Actif], [Description du risque], [V], [I], [V×I], [Niveau]),
  centre: (0, 1, 4, 5, 6, 7),
  taille: petit,
  marge: 4pt,
  ..risques.map(r => (
    [#r.id], [#r.menace], balisage(r.actifs), balisage(r.description),
    [#r.v], [#r.i], [#(r.v * r.i)], niveau(r),
  )).flatten(),
)

#let plan-traitement() = tableau(
  (auto, auto, 1fr, 3.6cm),
  ([Prio.], [Risque], [Mesures], [Risque résiduel]),
  centre: (0, 1),
  taille: petit,
  marge: 4pt,
  ..mesures.map(m => (
    [#m.id],
    [#m.risques.join(", ")],
    if m.at("acceptee", default: false) { [Aucune : risque accepté] } else {
      list(..m.actions.map(balisage))
    },
    balisage(m.residuel),
  )).flatten(),
)

// Tests de flux : Test | Depuis | Vers | Commande | Attendu | Résultat | Flux
#let tests-flux(mission, groupe: none) = tableau(
  (auto, 1.9cm, 1.9cm, 1fr, 1.8cm, 2.4cm, auto),
  ([Test], [Depuis], [Vers], [Commande], [Attendu], [Résultat], [Flux]),
  taille: tres-petit,
  marge: 3pt,
  ..triés(tests.filter(t => t.mission == mission and t.at("groupe", default: none) == groupe))
    .map(t => (
      [#t.id], balisage(t.depuis), balisage(t.vers), balisage(t.test),
      balisage(t.attendu), resultat(t), [#t.at("flux", default: "—")],
    )).flatten(),
)

// Tests d'une mission : # | Test | Résultat attendu | Résultat
#let tests-mission(mission) = tableau(
  (auto, 1fr, 3cm, 3.4cm),
  ([\#], [Test], [Résultat attendu], [Résultat]),
  centre: (0,),
  taille: petit,
  ..triés(tests.filter(t => t.mission == mission)).map(t => (
    [#t.id], balisage(t.test), balisage(t.attendu), resultat(t),
  )).flatten(),
)

// Cahier de recette : tous les tests, avec les mesures et risques vérifiés
#let cahier-recette() = tableau(
  (auto, 1fr, 2.6cm, 2.6cm, 1.6cm),
  ([Test], [Ce qui est vérifié], [Attendu], [Résultat], [Mesures \ (risques)]),
  taille: tres-petit,
  marge: 3pt,
  ..triés(tests).map(t => (
    nom-test(t),
    {
      if "depuis" in t [#balisage(t.depuis) → #balisage(t.vers) : ]
      balisage(t.test)
    },
    balisage(t.attendu),
    resultat(t),
    if t.mesures.len() == 0 [—] else [
      #t.mesures.map(str).join(", ") \ (#risques-du-test(t).join(", "))
    ],
  )).flatten(),
)

// Matrice de traçabilité : chaque risque, ses mesures, leurs tests, le statut
#let matrice-tracabilite() = tableau(
  (auto, auto, auto, 1fr, 3cm),
  ([Risque], [Niveau], [Mesures], [Tests], [Statut]),
  centre: (0, 1, 2),
  taille: petit,
  marge: 4pt,
  ..risques.map(r => {
    let ms = mesures-du-risque(r.id)
    let ts = triés(ms.map(m => tests-de-la-mesure(m.id)).flatten().dedup())
    let ok = ts.filter(t => t.statut == "ok").len()
    let statut = if ms.all(m => m.at("acceptee", default: false)) [Accepté]
      else if ts.len() == 0 [*Non testé*]
      else if ok == ts.len() [Validé (#ok/#ts.len())]
      else [En cours (#ok/#ts.len() réussis)]
    (
      [#r.id], niveau(r), [#ms.map(m => str(m.id)).join(", ")],
      if ts.len() == 0 [—] else [#ts.map(nom-test).join(", ")],
      statut,
    )
  }).flatten(),
)
