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
// Affiche tel quel report/preuves/<fichier>, la sortie d'une commande
// enregistrée par une tâche mise (`mise run host:proof`…), sinon un cadre
// « à compléter ». La figure est découpable entre pages (charte.typ).
// ------------------------------------------------------------------
#let preuve(fichier, legende) = figure(
  if fichier in fichiers.preuves {
    context if target() == "html" {
      html.elem("div", attrs: (class: "vv-proof", "data-file": fichier),
        raw(read("preuves/" + fichier), block: true))
    } else {
      block(
        width: 100%, inset: 6pt, stroke: 0.4pt + charte.gris, breakable: true,
        {
          show raw.where(block: true): set text(size: 7pt)
          show raw.where(block: true): block.with(width: 100%, inset: 0pt, stroke: none)
          align(left, raw(read("preuves/" + fichier), block: true))
        },
      )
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
