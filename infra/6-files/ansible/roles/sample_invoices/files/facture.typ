// Factures fictives du partage FacturesClients. Pour les refaire :
//   for n in 1 2 3; do typst compile --input n=$n --ignore-system-fonts \
//     --font-path ../../../../../../report/fonts facture.typ facture-$n.pdf; done
// puis renommer selon le numéro de chaque facture.
#let factures = (
  (numero: "FC-2026-0412", date: "12/10/2026", client: "Restaurant Exemple A",
   lignes: (("Bordeaux rouge 2022, carton de 6", 12, 54.0), ("Entre-deux-Mers 2024, carton de 6", 8, 42.0))),
  (numero: "FC-2026-0431", date: "03/11/2026", client: "Cave Exemple B",
   lignes: (("Saint-Émilion 2020, carton de 6", 10, 132.0), ("Crémant de Bordeaux, carton de 6", 15, 58.5))),
  (numero: "FC-2026-0458", date: "01/12/2026", client: "Enseigne Exemple C",
   lignes: (("Bordeaux rouge 2022, carton de 6", 240, 45.0), ("Bordeaux rosé 2025, carton de 6", 120, 36.0))),
)
#let f = factures.at(int(sys.inputs.n) - 1)
#let euros(x) = {
  let cents = calc.round(x * 100)
  let entier = str(calc.quo(int(cents), 100)).clusters().rev().chunks(3).map(c => c.rev().join()).rev().join("\u{202f}")
  entier + "," + if calc.rem(int(cents), 100) < 10 { "0" } + str(calc.rem(int(cents), 100)) + " €"
}
#let ht = f.lignes.map(l => l.at(1) * l.at(2)).sum()
#set document(title: "Facture " + f.numero + " (spécimen)", date: none)
#set page(paper: "a4", margin: 2.2cm, background: rotate(-40deg, text(size: 82pt, fill: luma(225), weight: "bold")[SPÉCIMEN]))
#set text(font: "Source Sans 3", lang: "fr", size: 11pt)
#text(size: 18pt, weight: "bold")[Vino Veritas] \
Négociant en vins, Bordeaux — entreprise fictive (TP)
#v(1cm)
*Facture #f.numero* du #f.date \
Client : #f.client (fictif)
#v(0.6cm)
#table(columns: (1fr, auto, auto, auto), align: (left, right, right, right), stroke: 0.5pt + luma(170), inset: 7pt,
  [*Désignation*], [*Quantité*], [*Prix HT*], [*Total HT*],
  ..f.lignes.map(l => (l.at(0), str(l.at(1)), euros(l.at(2)), euros(l.at(1) * l.at(2)))).flatten())
#align(right)[Total HT : #euros(ht) \ TVA 20 % : #euros(ht * 0.2) \ *Total TTC : #euros(ht * 1.2)*]
#v(1cm)
Document de démonstration, sans valeur comptable.
