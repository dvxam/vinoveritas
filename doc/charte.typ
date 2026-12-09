// ==================================================================
// Charte graphique du rapport
//
// Choisie à la compilation : typst compile --input style=bordeaux …
// (classique par défaut). Chaque charte, dans styles/, fournit :
//   jetons              couleurs et tailles lues par macros.typ (tableaux…)
//   mise-en-page(infos) règles de page, polices et titres (#show: …)
//   page-titre(infos)   page de titre
// ==================================================================
#import "styles/classique.typ" as classique
#import "styles/bordeaux.typ" as bordeaux
#import "styles/marine.typ" as marine
#import "styles/bouteille.typ" as bouteille

#let chartes = (classique: classique, bordeaux: bordeaux, marine: marine, bouteille: bouteille)
#let nom-charte = sys.inputs.at("style", default: "classique")
#if nom-charte not in chartes {
  panic("style inconnu : " + nom-charte + " (" + chartes.keys().join(", ") + ")")
}
#let charte = chartes.at(nom-charte)
