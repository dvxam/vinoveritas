// ==================================================================
// Fonctions partagées par toutes les sections du rapport
//
// Ce fichier est importé par le fichier principal et par chaque section
// (#import "../macros.typ": *) : une section incluse par #include ne voit
// pas les définitions du fichier principal, d'où ce fichier à part.
// ==================================================================


#import "charte.typ" as charte

// ------------------------------------------------------------------
// Couleurs
// ------------------------------------------------------------------
// Niveaux de risque (matrice de risques) : teintes de la charte
#let risque-faible   = charte.jetons.niveaux.faible
#let risque-moyen    = charte.jetons.niveaux.moyen
#let risque-eleve    = charte.jetons.niveaux.eleve
#let risque-critique = charte.jetons.niveaux.critique

// Matrice des flux (vue d'ensemble zone par zone)
#let flux-autorise = rgb("#C8E6C9")
#let flux-limite   = rgb("#FFF59D")
#let flux-refuse   = rgb("#FFCDD2")


// ------------------------------------------------------------------
// Tailles de texte (équivalents LaTeX, d'après la taille du texte de
// la charte)
// ------------------------------------------------------------------
#let petit      = charte.jetons.tailles.petit       // \small
#let tres-petit = charte.jetons.tailles.tres-petit  // \footnotesize
#let minuscule  = charte.jetons.tailles.minuscule   // \scriptsize


// ------------------------------------------------------------------
// Marqueur de contenu à rédiger : #todo[...]
// ------------------------------------------------------------------
#let todo(corps) = context if target() == "html" {
  html.elem("span", attrs: (class: "vv-todo"), [À compléter : #corps])
} else {
  text(fill: red, emph[[À compléter : #corps]])
}


// ------------------------------------------------------------------
// Chemin de partage réseau : #partage("RH") donne \\FS01\RH
// ------------------------------------------------------------------
#let partage(nom) = raw("\\\\FS01\\" + nom)


// ------------------------------------------------------------------
// Renvoi vers une section : #section(<m2-flux>) donne « section 3.6 »
// (\ref en LaTeX ; l'étiquette est posée après le titre : == Titre <m2-flux>)
// ------------------------------------------------------------------
#let section(etiquette) = [section~#ref(etiquette, supplement: none)]


// ------------------------------------------------------------------
// Tableaux (équivalent de xltabular / longtable avec booktabs)
//
// #tableau(
//   (auto, 1fr, 2.8cm),        largeur de chaque colonne :
//                                auto = l ou c, 1fr = L ou C, 2.8cm = P{2.8cm}
//   ([Titre 1], [Titre 2], …),  ligne d'en-tête, mise en gras et sur fond gris
//   centre: (0, 4),            numéros des colonnes centrées (0 = la première)
//   taille: petit,             taille du texte (par défaut : celle du texte courant)
//   marge: 4pt,                espace à gauche et à droite des cellules (\tabcolsep)
//   [a], [b], [c],             puis les cellules, ligne par ligne
// )
//
// Le tableau peut être coupé entre deux pages : l'en-tête est répété en
// haut de chaque page, le trait du bas en bas de chaque page. Un trait fin
// gris sépare les lignes du corps (\sep en LaTeX), sans rien à écrire.
// Dans une cellule, une liste Typst ordinaire (« - … ») remplace
// \puce … \newline.
// ------------------------------------------------------------------
#let tableau(
  colonnes,
  entete,
  centre: (),
  taille: auto,
  marge: 6pt,
  ..cellules,
) = context if target() == "html" {
  table(
    columns: colonnes,
    table.header(..entete),
    ..cellules,
  )
} else {
  let t = charte.jetons.tableau
  // Texte des cellules aligné à gauche, sans justification
  set par(justify: false)
  set text(size: taille) if taille != auto
  // En-tête en gras (fonctionne aussi pour une cellule fusionnée)
  show table.cell.where(y: 0): set text(weight: "bold", fill: t.entete-texte)
  table(
    columns: colonnes,
    align: (x, y) => (if x in centre { center } else { left }) + top,
    inset: (x: marge, y: 0.5em),
    fill: (x, y) => if y == 0 { t.entete-fond } else if calc.even(y) { t.zebre },
    // Trait fin au-dessus de chaque ligne du corps, sauf la première
    stroke: (x, y) => if y >= 2 and t.trait-ligne != none { (top: t.trait-ligne) },
    // Traits du haut, sous l'en-tête et du bas (\toprule, \midrule,
    // \bottomrule), si la charte en a
    table.header(
      ..if t.trait-fort != none { (table.hline(stroke: t.trait-fort),) },
      ..entete,
      ..if t.trait-entete != none { (table.hline(stroke: t.trait-entete),) },
    ),
    ..cellules,
    ..if t.trait-fort != none { (table.footer(
      table.hline(stroke: t.trait-fort),
      // Cellule vide sans marge : sinon une bande grise suit le tableau
      table.cell(colspan: colonnes.len(), inset: 0pt, fill: none)[],
    ),) },
  )
}


// ------------------------------------------------------------------
// Cellules colorées
// À placer directement parmi les cellules d'un #tableau.
// ------------------------------------------------------------------
// Niveaux de risque : couleur et libellé
#let badge-html(classe, corps) = context if target() == "html" {
  html.elem("span", attrs: (class: classe), corps)
} else {
  corps
}

#let faible   = table.cell(fill: risque-faible, badge-html("vv-badge vv-faible")[Faible])
#let moyen    = table.cell(fill: risque-moyen, badge-html("vv-badge vv-moyen")[Moyen])
#let eleve    = table.cell(fill: risque-eleve, badge-html("vv-badge vv-eleve")[Élevé])
#let critique = table.cell(fill: risque-critique, badge-html("vv-badge vv-critique")[*Critique*])

// Matrice des flux : #autorise[AD et SMB], #limite[SSH (temporaire)], #refuse
#let autorise(corps) = table.cell(fill: flux-autorise, badge-html("vv-flux vv-autorise", corps))
#let limite(corps)   = table.cell(fill: flux-limite, badge-html("vv-flux vv-limite", corps))
#let refuse          = table.cell(fill: flux-refuse, badge-html("vv-flux vv-refuse")[Refusé])


// ------------------------------------------------------------------
// Fichiers présents dans report/captures et report/preuves.
//
// Typst ne sait pas tester l'existence d'un fichier : la tâche
// `mise run report:index` (lancée avant chaque compilation) en écrit la
// liste dans build/fichiers.json.
// ------------------------------------------------------------------
#let fichiers = json("build/fichiers.json")

// Cadre « à compléter » à la place d'un fichier absent
#let manquant(chemin, corps) = context if target() == "html" {
  html.elem("div", attrs: (class: "vv-missing", "data-path": chemin), {
    html.elem("strong")[À compléter]
    [ — #corps ]
    html.elem("code", chemin)
  })
} else {
  rect(
    width: 90%, height: 2cm, stroke: 0.4pt, align(center + horizon)[
      #todo[#corps] \
      #text(size: tres-petit, raw(chemin))
    ],
  )
}

// ------------------------------------------------------------------
// Captures d'écran : #capture("m3-01-libvirt-reseaux.png", [Réseaux libvirt])
//
// Affiche report/captures/<fichier> s'il existe, sinon un cadre « à
// compléter ». Non flottante : la capture reste à l'endroit où elle est
// citée.
// ------------------------------------------------------------------
#let capture(fichier, legende) = figure(
  if fichier in fichiers.captures {
    context if target() == "html" {
      html.elem("img", attrs: (src: "captures/" + fichier, alt: fichier))
    } else {
      image("captures/" + fichier, width: 100%)
    }
  } else {
    manquant("captures/" + fichier)[capture : #legende]
  },
  caption: legende,
)

// ------------------------------------------------------------------
// Liens vers le dépôt GitHub du projet
// ------------------------------------------------------------------
#let depot-github = "https://github.com/dvxam/vinoveritas"

#let gh-fichier(chemin, texte: none) = link(
  depot-github + "/blob/main/" + chemin,
  if texte != none { texte } else { raw(chemin) },
)

#let gh-dossier(chemin, texte: none) = link(
  depot-github + "/tree/main/" + chemin,
  if texte != none { texte } else { raw(chemin) },
)

// ------------------------------------------------------------------
// Preuves tirées du labo : #preuve("host-verify.txt", [Contrôles de l'hôte])
//
// Affiche report/preuves/<fichier>, produit par le callback `proof` via
// `mise run proof <étape>`, sinon un cadre « à compléter ».
//
// En annexe, on appelle #preuve(fichier, legende) sans filtre : chaque
// contrôle (`--- [rôle] Titre ---`) apparaît complet et visuellement
// séparé. Dans le corps des missions, on peut cibler ou raccourcir
// l'affichage PDF :
//   sections: ("password policy",)  ne garde que les contrôles cités
//   filtre: "policy|masquerade"     filtre les lignes de sortie
//   max-lignes: 20                  tronque avec renvoi vers l'annexe
// ------------------------------------------------------------------
#let _preuve-est-structuree(texte) = texte.contains("\n--- ") or texte.starts-with("--- ")

// Séparateur exact du callback `proof` : certaines commandes (chronyc sources)
// affichent aussi une ligne de « = », d'une autre longueur.
#let _preuve-separateur = "=" * 72

#let _preuve-decouper(texte) = {
  // Sépare le fichier en blocs typés : en-tête/résumé ("bandeau") et contrôles ("controle").
  let lignes = texte.split("\n")
  let blocs = ()
  let courant = none
  let i = 0
  while i < lignes.len() {
    let l = lignes.at(i)
    if l == _preuve-separateur {
      if courant != none { blocs.push(courant); courant = none }
      let contenu = ()
      i += 1
      while i < lignes.len() and lignes.at(i) != _preuve-separateur {
        contenu.push(lignes.at(i))
        i += 1
      }
      blocs.push((type: "bandeau", titre: "", lignes: contenu))
    } else if l.starts-with("--- ") and l.ends-with(" ---") {
      if courant != none { blocs.push(courant) }
      let titre = l.slice(4, l.len() - 4)
      courant = (type: "controle", titre: titre, lignes: ())
    } else if courant != none {
      courant.lignes.push(l)
    }
    i += 1
  }
  if courant != none { blocs.push(courant) }
  // Retire les lignes vides de fin de chaque contrôle
  blocs.map(b => {
    let ls = b.lignes
    while ls.len() > 0 and ls.last().trim() == "" { ls = ls.slice(0, ls.len() - 1) }
    (type: b.type, titre: b.titre, lignes: ls)
  })
}

#let _preuve-ligne-structurelle(l) = (
  l.starts-with("$ ")
    or l.starts-with("[OK]")
    or l.starts-with("[FAIL]")
    or l.starts-with("[UNREACHABLE]")
    or l.starts-with("[systemd]")
    or l.starts-with("[stat]")
    or l.starts-with("[http]")
    or l.starts-with("[file]")
    or l.starts-with("# (")
    or (l.starts-with("[") and l.ends-with("]"))
)

#let _preuve-filtrer-lignes(lignes, filtre: none, max-lignes: none) = {
  let out = lignes
  if filtre != none {
    let rx = if type(filtre) == regex { filtre } else { regex(filtre) }
    let gardees = ()
    let masquees = 0
    for l in out {
      if _preuve-ligne-structurelle(l) or l.trim() == "" or l.contains(rx) {
        gardees.push(l)
      } else {
        masquees += 1
      }
    }
    if masquees > 0 {
      gardees.push("# (" + str(masquees) + " lignes masquées par filtre — voir l'annexe)")
    }
    out = gardees
  }
  if max-lignes != none and out.len() > max-lignes {
    // Conserve les verdicts [OK]/[FAIL] en fin de bloc
    let verdicts = ()
    let corps = out
    while corps.len() > 0 and (corps.last().starts-with("[OK]") or corps.last().starts-with("[FAIL]") or corps.last().starts-with("[UNREACHABLE]")) {
      verdicts.insert(0, corps.last())
      corps = corps.slice(0, corps.len() - 1)
    }
    let quota = calc.max(1, max-lignes - verdicts.len())
    if corps.len() > quota {
      let reste = corps.len() - quota
      out = corps.slice(0, quota) + ("... (+" + str(reste) + " lignes — voir la sortie complète en annexe)",) + verdicts
    }
  }
  out
}

#let _preuve-preparer-blocs(texte, sections: none, filtre: none, max-lignes: none) = {
  let blocs = _preuve-decouper(texte)
  let cibles = if sections == none {
    none
  } else if type(sections) == str {
    (lower(sections),)
  } else {
    sections.map(s => lower(s))
  }
  let res = ()
  for b in blocs {
    if b.type == "bandeau" {
      if cibles == none { res.push(b) }
    } else {
      let ok = cibles == none or cibles.any(c => lower(b.titre).contains(c))
      if ok {
        res.push((
          type: "controle",
          titre: b.titre,
          lignes: _preuve-filtrer-lignes(b.lignes, filtre: filtre, max-lignes: max-lignes),
        ))
      }
    }
  }
  res
}

#let _preuve-blocs-en-texte(blocs) = {
  let parties = ()
  for b in blocs {
    if b.type == "bandeau" {
      parties.push(_preuve-separateur + "\n" + b.lignes.join("\n") + "\n" + _preuve-separateur)
    } else {
      parties.push("--- " + b.titre + " ---\n" + b.lignes.join("\n"))
    }
  }
  parties.join("\n\n")
}

#let _preuve-rendu-pdf(blocs) = block(
  width: 100%,
  breakable: true,
  {
    show raw.where(block: true): set text(size: 7pt)
    show raw.where(block: true): block.with(width: 100%, inset: 0pt, stroke: none)
    for (idx, b) in blocs.enumerate() {
      if idx > 0 { v(4pt) }
      if b.type == "bandeau" {
        block(
          width: 100%,
          inset: (x: 7pt, y: 4pt),
          fill: rgb("#EEF2F7"),
          stroke: (left: 2pt + charte.marine, rest: 0.4pt + charte.gris),
          align(left, raw(b.lignes.join("\n"), block: true)),
        )
      } else {
        block(
          width: 100%,
          breakable: true,
          stroke: 0.4pt + rgb("#C5CED8"),
          radius: 2pt,
          {
            block(
              width: 100%,
              sticky: true,
              inset: (x: 7pt, y: 3pt),
              fill: rgb("#F3F5F8"),
              stroke: (bottom: 0.4pt + rgb("#C5CED8")),
              align(left, text(size: 7.5pt, weight: "bold", fill: charte.marine, b.titre)),
            )
            block(
              width: 100%,
              inset: (x: 7pt, y: 4pt),
              align(left, raw(b.lignes.join("\n"), block: true)),
            )
          },
        )
      }
    }
  },
)

#let preuve(
  fichier,
  legende,
  sections: none,
  filtre: none,
  max-lignes: none,
) = figure(
  if fichier in fichiers.preuves {
    let brut = read("preuves/" + fichier).trim()
    let est-extrait = sections != none or filtre != none or max-lignes != none
    if _preuve-est-structuree(brut) {
      let blocs = _preuve-preparer-blocs(
        brut, sections: sections, filtre: filtre, max-lignes: max-lignes,
      )
      context if target() == "html" {
        let attrs = (class: "vv-proof", "data-file": fichier)
        if est-extrait { attrs.insert("data-excerpt", "true") }
        html.elem("div", attrs: attrs, raw(_preuve-blocs-en-texte(blocs), block: true))
      } else {
        _preuve-rendu-pdf(blocs)
      }
    } else {
      let texte = if max-lignes != none or filtre != none {
        _preuve-filtrer-lignes(brut.split("\n"), filtre: filtre, max-lignes: max-lignes).join("\n")
      } else {
        brut
      }
      context if target() == "html" {
        let attrs = (class: "vv-proof", "data-file": fichier)
        if est-extrait { attrs.insert("data-excerpt", "true") }
        html.elem("div", attrs: attrs, raw(texte, block: true))
      } else {
        block(
          width: 100%, inset: 6pt, stroke: 0.4pt + charte.gris, breakable: true,
          {
            show raw.where(block: true): set text(size: 7pt)
            show raw.where(block: true): block.with(width: 100%, inset: 0pt, stroke: none)
            align(left, raw(texte, block: true))
          },
        )
      }
    }
  } else {
    manquant("preuves/" + fichier)[preuve : #legende]
  },
  kind: "preuve",
  supplement: [Preuve],
  caption: legende,
)


// ------------------------------------------------------------------
// Date du jour en français (\today) : « 25 novembre 2026 »
// ------------------------------------------------------------------
#let date-fr(d) = {
  let mois = (
    "janvier", "février", "mars", "avril", "mai", "juin", "juillet",
    "août", "septembre", "octobre", "novembre", "décembre",
  )
  let jour = if d.day() == 1 { [1#super[er]] } else { str(d.day()) }
  [#jour #mois.at(d.month() - 1) #d.year()]
}
