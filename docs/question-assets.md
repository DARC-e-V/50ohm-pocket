# Fragen- und Kursdaten aktualisieren

Die geführten Kurse der dritten Auflage werden beim Laden aus drei gebündelten
Quellen zusammengesetzt:

- `https://50ohm.de/past/assets/question_index.json` liefert Editions- und
  Section-Zuordnung sowie vorhandene Lösungswege.
- `https://50ohm.de/past/assets/toc/*.json` legt Kapitel- und Section-Reihenfolge
  fest und liefert die Links zu den Lernvideos von DL2YMR.
- Die mit der App ausgelieferte `assets/questions3/Questions.json` liefert
  Fragetexte, Antworten und Bilder.

Die Original-Metadaten liegen unter `assets/questions3/question_index.json`
und `assets/questions3/toc/{N,E,NE,A,EA,NEA}.json`. Jede Frage steht genau einmal
in `Questions.json`. Die sechs vollständigen Kursdateien sowie `solutions.json`
und `videos.json` entfallen. Lösungshinweise werden aus dem Index und
Videozuordnungen aus den TOCs abgeleitet.

## Bedeutung der Editionen

Editionen sind konkrete Lernwege und dürfen nicht allein aus Prüfungsklassen
abgeleitet werden:

| Edition | Enthaltene Fragen |
| --- | --- |
| `N` | Betrieb, Vorschriften und Technik N |
| `NE` | Betrieb, Vorschriften sowie Technik N und E |
| `NEA` | Betrieb, Vorschriften sowie Technik N, E und A |
| `E` | nur Technik E |
| `EA` | nur Technik E und A |
| `A` | nur Technik A |
Die Liste `editions` im Fragenindex ist die maßgebliche Information, in welchen
Lernwegen eine Frage vorkommt.

Die SWL-Edition ist derzeit ausdrücklich nicht Bestandteil der App. Für die
sechs regulären Lernwege verwenden gemeinsame Fragen dieselbe Section. Außerdem
wird der Index nach Frage-ID sortiert und enthält daher keine Kapitel- oder
Section-Reihenfolge.  Dafür werden die veröffentlichten TOCs verwendet. Der
Index bleibt die maßgebliche Quelle für die Zuordnung einer Frage. Die
Video-URL einer Section verweist bereits auf den passenden Zeitstempel im
zugehörigen Lernvideo. Fehlt sie, verwendet der Loader ersatzweise die
Video-URL des übergeordneten Kapitels.

`QuestionCatalog` prüft alle sechs Kurse auf vollständige und eindeutige
Fragenzuordnung. `CatalogRepository` lädt und validiert die Quellen einmal.
Jede Kursansicht erhält eigene Navigationslisten und teilt ausschließlich
unveränderliche Fragenobjekte mit anderen Ansichten. Filtern oder ein
Kurswechsel verändert dadurch keine anderen Kurse.

Vom Repository-Wurzelverzeichnis aus aktualisieren:

```sh
.fvm/flutter_sdk/bin/dart tool/update_question_assets.dart
```

Das Skript benötigt keine lokalen Nachbar-Repositories und zieht sich den
Index der dritten Auflage von 50ohm.de/past. Es schreibt erst dann Dateien,
wenn Index, sämtliche TOCs und alle sechs Lernwege vollständig geprüft wurden.
Fehlende, unbekannte oder doppelte Frage-IDs sowie ungültige oder widersprüchliche
Video-Zuordnungen führen zum Abbruch. Es aktualisiert ausschließlich
`question_index.json` und die sechs TOCs; `Questions.json` und der
Migrationsschnappschuss bleiben unverändert. Derselbe Validator wird in App
und Werkzeug verwendet. Für lokale Quellen und ein anderes Zielverzeichnis
stehen `--question-index`, `--toc-base-url` und `--assets-dir` zur Verfügung.

Die App lädt diese Daten nicht selbstständig. Aktualisierungen werden geprüft,
gemeinsam mit einem App-Release ausgeliefert und funktionieren anschließend
vollständig offline.

## Vierte Auflage importieren

Das BNetzA-Archiv wird lokal importiert, ohne Fragen, SVGs, Alternativtexte oder
die ursprünglichen Lizenzhinweise zu bearbeiten:

```sh
python3 tool/import_question_catalog4.py /pfad/PruefungsfragenZIPAuflage4.zip
.fvm/flutter_sdk/bin/dart tool/update_question_assets.dart \
  --question-index https://50ohm.de/assets/question_index.json \
  --toc-base-url https://50ohm.de/assets/toc \
  --assets-dir assets/questions4
```

Der Import schreibt `assets/questions4/Questions.json`, die originale
`README.txt`, einen Quellennachweis `source.json` mit
Archiv-Prüfsumme sowie die SVGs unter `assets/svgs4/`. Er prüft Fragenummern,
Antworten, SVG-Verweise und vollständige direkte Alternativtexte vor dem
Schreiben und überschreibt keine abweichenden vorhandenen Dateien.
Mit `--assets-root` kann ein separates Testverzeichnis gewählt werden.
Der zweite Befehl prüft und übernimmt den aktuellen 50ohm-Index und die TOCs
für dieselbe Auflage. Vollständige Kursdateien werden nicht erzeugt.

Die Alternativtexte stehen ausschließlich in `alt` und `alt_a` bis `alt_d`
im Fragen-JSON. Die zusätzliche `Alternativtexte.json` aus dem Archiv wird
nicht importiert oder mit der App ausgeliefert.

Fragebilder geben ihren offiziellen `alt`-Text als separates Bild-Fokusziel
an VoiceOver und TalkBack weiter. Das gilt im Training, in der
Prüfungssimulation und bei der Nachbesprechung. Die internen SVG-/PNG-Knoten
werden dabei ausgeblendet, damit die Beschreibung nur einmal vorgelesen wird.
Antwortbilder verwenden entsprechend `alt_a` bis `alt_d`. Die Beschreibung
ist Teil der jeweiligen Auswahltaste, zusammen mit deren Auswahlzustand;
sie erzeugt kein zweites Fokusziel. Im Training wird sie anhand der Bild-ID,
in Prüfungen anhand des ursprünglichen Antwortindex zugeordnet, sodass sie
auch nach dem Mischen beim richtigen Bild bleibt. Fehlende Beschreibungen
werden als „Antwortbild. Keine Bildbeschreibung verfügbar.“ angesagt.
Auflage 3 enthält keine Beschreibungen; bei fehlendem oder leerem `alt` wird
„Abbildung zur Frage. Keine Bildbeschreibung verfügbar.“ angesagt.

Die Metadaten im Original-JSON nennen abweichend den 24. Dezember 2026 als
Gültigkeitsbeginn. `source.json` hält separat die Bezeichnung „4. Auflage,
Dezember 2026“ und den 1. April 2027 aus dem offiziellen PDF-Vorwort fest.
Die Originaldatei bleibt unverändert. Für beide Auflagen gelten vorerst die
Hilfsmittel von 2024.

Unter „Einstellungen → PDFs“ steht vor der „Danger Zone“ auf iOS der
„VoiceOver-PDF-Modus“, auf Android der „TalkBack-PDF-Modus“. Er ist
standardmäßig ausgeschaltet: Die Hilfsmittel verwenden dann wie bisher
PDFx mit vertikalem Scrollen und Pinch-Zoom. Die Auswahl wird in der
vorhandenen Hive-Einstellungsdatenbank gespeichert und beim nächsten Öffnen
des Dokuments in Kursübersicht, Training und Prüfungssimulation angewandt.

Im eingeschalteten Modus verwendet die gemeinsame Hilfsmittelansicht auf iOS
eine eingebettete PDFKit-Ansicht und auf Android AndroidX PDF 1.0.0-beta01, adaptiert aus der
DARC-App. Die nativen Text- und Accessibility-Knoten bleiben erhalten;
Seitenwechsel sind zusätzlich über beschriftete Schaltflächen möglich.
Android unterstützt die integrierte Ansicht ab API 35 oder ab API 31 mit
SDK-Erweiterung 13. Auf älteren Geräten wird die PDF-Datei offline in den
App-Cache kopiert und kann über einen auf diesen Ordner begrenzten
FileProvider mit Leseberechtigung in einer PDF-App geöffnet werden.
Die Mindestversion der App bleibt unverändert. AndroidX PDF benötigt zum
Bauen SDK 36 mit Erweiterung 19; die globale Gradle-Konfiguration darf diese
Erweiterung nicht zurücksetzen. Die nativen AndroidX-Lizenztexte stammen
unverändert aus den verwendeten AARs und werden über LicenseRegistry ergänzt.
Die Original-PDF von 2024 enthält auf mehreren Seiten fehlerhafte
Zeichenzuordnungen (beispielsweise ab Seite 3). Sowohl PDFKit als auch AndroidX
liefern dort teilweise unverständlichen Text. Für diese Seiten wird auf die
angekündigte barrierefreie Hilfsmitteldatei der Bundesnetzagentur gewartet.

## LaTeX-Darstellung

Fragen, Antworten und Prüfungssimulation verwenden gemeinsam
`lib/widgets/catalog_text.dart`. Der Text wird vor der HTML-Verarbeitung in
Fließtext und Formeln zerlegt; dadurch bleiben etwa `<` und `>` innerhalb
von Formeln erhalten. Außerhalb von Formeln werden die Textregeln aus
[50ohm renderer/latex.py](https://github.com/DARC-e-V/50ohm/blob/main/renderer/latex.py)
und `question_html_renderer.py` umgesetzt: `~` als geschütztes Leerzeichen,
`\dots`, `\S`, `\enquote{…}` und `\underline{…}`. Bestehendes HTML aus
Auflage 3 wird weiter unterstützt, einschließlich verschachtelter Formatierung.

Die Makros in `lib/rendering/catalog_latex.dart` entsprechen
[50ohm assets/latex.js](https://github.com/DARC-e-V/50ohm/blob/main/assets/latex.js).
Sie werden dem vorhandenen `flutter_math_fork` über `TexParserSettings`
übergeben. Dazu gehören `\num`, `\numrange`, `\qty`, `\qtyrange`, `\unit`,
`\symup` sowie die Einheiten und Präfixe. Zahlen behalten Dezimaltrennzeichen
und Vorzeichen; Tausendergruppen, Nachkommastellen und Exponenten werden wie
auf der Website formatiert. Gradangaben erhalten keinen zusätzlichen Abstand
vor dem Gradzeichen. Bereiche unterstützen die Option `range-phrase`.
Der Standard-Bis-Strich wird ausdrücklich als „–“ übergeben, da Flutter Math
die KaTeX-Textligatur `\text{--}` sonst als zwei Bindestriche darstellt.

Inline-Formeln (`$…$`, `\(…\)`) verwenden den Textmodus, Display-Formeln
(`$$…$$`, `\[…\]`) den Displaymodus. Lange Ausdrücke werden weiterhin an
mathematischen Umbruchstellen aufgeteilt und bei Bedarf auf die verfügbare
Breite verkleinert. Die JSON-Quellen bleiben unverändert.
Die Teilstücke und angrenzender Fließtext werden an der alphabetischen
Grundlinie ausgerichtet, damit Hochzahlen, Zahlen und Einheiten nicht
gegeneinander versetzt sind. Die Schriftvergrößerung wird einmal über den
umgebenden Inline-Span angewandt. Auch ein verkleinertes, nicht weiter
teilbares Formelstück meldet seine entsprechend skalierte Grundlinie.
`CatalogText` verwendet für Frage und Antworten einheitlich `bodyLarge`
(standardmäßig 16 statt bisher 22), passend zur normalen Schrift in
Lesezeichen und Einstellungen. Das gilt auch in der Prüfungssimulation.
Die Schriftgrößeneinstellung skaliert diesen Grundwert proportional.

Nur in Auflage 4 ergänzt `catalog_quantity_speech.dart` deutsche Vorlesetexte
für Zahlen, Mengen, Einheiten und Bereiche. Beispielsweise wird
`\qty{146}{\mega\hertz}` als „146 Megahertz“ und ein Frequenzbereich mit
„bis“ vorgelesen. Dezimalstellen werden einzeln ausgesprochen, damit auch
führende und nachgestellte Nullen erhalten bleiben. SI-Präfixe, Einheitenprodukte
und „pro“-Einheiten werden vor der visuellen Makro-Auflösung ausgewertet.
Wissenschaftliche Zahlenschreibweise wird als „mal 10 hoch …“ gelesen.

`CatalogText` verwendet die Quellauflage der geöffneten Frage oder Prüfung,
auch wenn die globale Einstellung davon abweicht. Auflage 3 verwendet weiter
ihre bisherige Screenreader-Ausgabe. Die sichtbaren Texte und ihr Layout ändern
sich durch die Vorlesefassung nicht. Vollständig erkannte Fragen und Antworten
erhalten eine zusammenhängende Ansage; bei gemischten Ausdrücken werden nur
erkannte Teilstücke ergänzt. `catalog_math_speech.dart` liest Gleichungen,
Brüche, Wurzeln, Potenzen, Indizes, Vergleiche, Beträge, Funktionen und Produkte
anhand derselben mathematischen Knoten wie der Renderer:
`R = \dfrac{I}{U}` wird „R gleich I geteilt durch U“, `R = U \cdot I` wird
„R gleich U mal I“. Zusammengesetzte Bruchteile erhalten gesprochene Klammern,
damit ihre Zuordnung eindeutig bleibt. „Ende der Wurzel“ schließt den Radikanden
auch dann eindeutig ab, wenn anschließend eine Division oder Multiplikation
folgt. Griechische Zeichen erhalten ausgeschriebene Namen wie „Lambda“ und „Pi“;
Indizes bleiben als „Index …“ erhalten. Eingebettete Einheiten werden vor der
visuellen Makro-Auflösung ausgeschrieben, einschließlich der fünf expliziten
`parse-numbers = false`-Mengen. Mehrstellige Basen wie `10^2` bleiben eine Zahl.
Quizantworten werden weder ausgewertet noch fachlich korrigiert.
Die Vorlesefassung trägt ein deutsches Sprachattribut (`de-DE`). Diese Regeln
gelten ausschließlich für Auflage 4. Neue, unbekannte Notation wird nicht geraten.
Die Tests erfassen alle 3.753 Formelstellen der Auflage 4 sowie die 3.299
regulären Zahlen-/Einheiten-Makros. Handgeprüfte Beispiele sichern insbesondere
verschachtelte Brüche, die Wurzelgrenzen und den Nenner `2 · π` aus AK103 ab.
Widgettests prüfen zusätzlich die Auswahlschalter, Training und Prüfung samt
Ergebnisansicht, die Quellauflage, das Sprachattribut und identische
Render-Geometrie. Die tatsächliche VoiceOver-Aussprache muss im Simulator oder
auf einem Gerät geprüft werden.

Die Tests vergleichen Zahlen und Makro-Syntaxbäume mit unabhängig durch das
originale 50ohm-JavaScript erzeugten Referenzwerten in
`test/fixtures/catalog_latex.json` (inklusive Quell-URL und SHA-256).
Zusätzlich werden alle Formeln beider Auflagen geparst sowie schmale Ansichten,
große Schrift, HTML und die zugängliche Ausgabe der Textbefehle geprüft.

## Übungslinks aus der Website

Die App registriert auf iOS und Android das Schema `fiftyohm`. Das feste Format
für den späteren Website-Button lautet:

```text
fiftyohm://train?edition=4&course=NEA&section=erste_schritte
```

`edition` ist `3` oder `4`, `course` eines von `N`, `E`, `NE`, `A`, `EA`, `NEA`.
`section` ist die vorhandene Abschnitts-Ident aus TOC und Fragenindex, keine
Kapitelnummer. Alle drei Parameter sind erforderlich und müssen jeweils genau
einmal vorkommen. Unbekannte Auflagen, Kurse oder Abschnitte werden mit einer
verständlichen Meldung abgewiesen. Es werden nur die gebündelten Daten geladen.

Der Link öffnet die normale Fragerunde dieses Abschnitts einschließlich ihrer
Abschlussansicht. Kurs und Auflage gelten für diese Runde, ohne die allgemeine
Kurs-, Auflagen- oder Lernmodusauswahl zu ändern. Bilder, Vorlesetexte,
Lernmaterial-Link und Antwortereignisse verwenden die Quellauflage des Links.
Der vorhandene Lernstand wird wie beim normalen Training fortgeführt; bei der
Rückkehr zur Übersicht aktualisiert sich die Fortschrittsanzeige.

Die vorhandene Flutter-Navigation verarbeitet Android-Kaltstarts. Ein vor dem
Datenbankstart registrierter Listener puffert iOS-Startlinks und verarbeitet
weitere Links bei laufender App. Die normale Startansicht bleibt unter der
Fragerunde erhalten; auch vor dem Onboarding kann ein vollständiger Link zum
Training verwendet werden. Die App verwendet dafür keine zusätzliche Bibliothek.

Mit installiertem neuen Build lassen sich die Plattform-Links testen:

```sh
xcrun simctl openurl booted 'fiftyohm://train?edition=4&course=NEA&section=erste_schritte'
adb shell 'am start -a android.intent.action.VIEW -d "fiftyohm://train?edition=4&course=NEA&section=erste_schritte"'
```

Auf iOS muss gegebenenfalls der Systemdialog zum Öffnen der App bestätigt werden.
Der Generator und die Website werden in einem gesonderten Schritt angepasst.

## Auflage auswählen

Im Onboarding wird vor der Kursauswahl der Prüfungstermin erklärt:
bis einschließlich 31. März 2027 die dritte Auflage, ab 1. April 2027 die
vierte. Die Auswahl wird unter `catalogEdition` als `3` oder `4` gespeichert.
Bestehende Installationen ohne diese Einstellung verwenden weiterhin Auflage 3.
Unter „Einstellungen → Fragenkatalog“ ist der Wechsel in beide Richtungen
möglich; Kurs und Sortierung bleiben erhalten.

`CatalogScope` stellt die aktive Auflage bereit. Fragen, Kurse, Suche,
Lesezeichen, Übung und Prüfungssimulation verwenden deren Quellen. Bilder
kommen entsprechend aus `svgs3` oder `svgs4`. Offene Fragen und Prüfungsdaten
behalten ihre Quellauflage. Beim bestätigten Wechsel wird zur Lernübersicht
zurückgekehrt, damit keine Ansichten des alten Katalogs offen bleiben.
Links zu Auflage 3 verwenden `50ohm.de/past`, Links zu Auflage 4 `50ohm.de`.

## Äquivalenz zum bisherigen Datenbestand

`test/fixtures/catalog3_courses.json` ist aus den sechs Kursdateien vor dem
Umbau eingefroren; nur die Fragenobjekte sind durch ihre IDs ersetzt. Die
Tests vergleichen sämtliche Kapitel, Überschriften, Section-IDs, Fragen und
deren Reihenfolge sowie die daraus entstehenden Navigationspositionen mit
dieser unabhängigen Referenz. Nur die obersten Kursnamen entsprechen inzwischen
der Kursauswahl im Onboarding, etwa „N + E + A: Alles“ statt „Klasse A“.
Die bisherigen Lösungs- und Videozuordnungen
liegen ebenfalls als Testreferenzen vor. Diese Fixtures werden ausschließlich
von Tests gelesen und nicht mit der App ausgeliefert.

## Alte Lernstände

`assets/migrations/legacy_v1.json` ist ein unveränderlicher Schnappschuss der
alten positionsbasierten Struktur. Die Migration liest ausschließlich diesen
Schnappschuss und schreibt Ereignisse mit stabilen Frage-IDs. Deshalb darf die
Datei beim späteren Aktualisieren der Kapitel nicht neu erzeugt oder ersetzt
werden.
