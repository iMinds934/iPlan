# iPlan – step del progetto

Target: iOS 17+, SwiftUI + SwiftData, SF Symbols, stile Apple, grafica dal file Sketch.

## Fatti
- [x] Step 1 – Design system (colori, font, mascotte)
- [x] Step A – Modello dati (Subject, StudyTask, StudySession)
- [x] Step B – Planner (divisione del materiale sui giorni, ripasso finale)
- [x] Step C – Onboarding, Create your study plan!, Review Your Plan
- [x] Step D – Home con anelli concentrici (max 3), Customize Rings, streak
- [x] Step E1 – Dettaglio materia: anelli + mascotte, schede, scheda Today
- [x] Step E1.1 – Correzioni: anelli per scheda (Today/Week/Month), niente tocco sugli anelli nel dettaglio, task spuntate in fondo come in Note, mini-mappa con check/stella e curva morbida, mascotte esclusa da VoiceOver
- [x] Step E1.2 – Anelli più grandi (la % non li tocca), bottoni Modify/Freeze in basso, card "All tasks completed for today" con conto alla rovescia, Today: finite le task, timer di 12 h (o "Skip") e poi il giorno successivo del piano, mai oltre il calendario; task saltate che restano; "Delete Subject", tratteggio della mappa fino al bordo

- [x] Step E2 – Scheda Week: "Distribution of hours" e "Summary of subject", scorrimento delle settimane
- [x] Step E3 – Scheda Month: calendario con giorni d'esame e di studio, "Exam deadline"
- [x] Step E4 – Anelli che "camminano" come Fitness (animati, pesati sui minuti; Week/Month salgono e scendono con la settimana/il mese mostrati), grafico Week con Swift Charts in scala
- [x] Planner v2 – ritmo per Study Mode (Chill 1h30 / Focus 3h / Hard 5h), sempre 2 giorni finali di ripasso (i giorni che avanzano diventano ripasso), blocchi ≤ 45 min e almeno 3 task al giorno, avviso "Unrealistic plan" se non ci sta
- [x] Step F – Mappa completa "Your Progress" (serpentina con tutti i giorni, coppa all'ultimo giorno)
- [x] Step F.1 – Mappa: sentiero a righe con curve morbide, ultimo nodo = giorno dell'esame (coppa), barra in alto trasparente; animazione solo per l'anello della materia aperta; Delete bloccato da congelata
- [x] Step G – "Your Study Plan" (icona libro), "Edit your study plan!" (tiene le task completate e ricalcola il resto), rientro: 2–6 giorni "Missed you!", 7+ giorni "Rebuild your study plan!" da capo
- [x] Step G.1 – PDF: capitoli letti dall'indice (task col nome del capitolo), slide riconosciute (pagine orizzontali → "Slides"); Edit mostra il materiale com'è stato creato (numero di pagine, PDF/slide sostituibile, sillabus); mappa che parte sotto la barra, "Your Progress" come titolo
- [x] Step H – "Modify your study plan!" dal bottone Modify Session (materiale come alla creazione); mappa: si apre sul giorno della mascotte, nodi = giorni di studio + esame, sentiero che finisce all'esame, coppa più grande
- [x] Step I – Sync con il Calendario di iPhone (calendario "Study Plan": un evento per giorno di studio + esame con promemoria; si aggiorna con Modify/Rebuild, sparisce con Delete); task spuntate barrate; Your Study Plan solo lettura; "Upload your file in .pdf"; deployment target iOS 17.0
- [x] Step J – Apple Intelligence (Foundation Models, iOS 26+): stima dei minuti per capitolo/argomento/pagina, con ripiego sull'algoritmo; planner a capacità giornaliera: impegni personali del Calendario, niente studio la domenica, nei festivi e nei giorni d'esame di altre materie, carico condiviso tra più esami (max 6 h al giorno); Month: tocco sul giorno → sessioni di studio + impegni personali; sync del Calendario anche in Modify
- [x] Step J.1 – Piani realistici: materiale nuovo spalmato su tutti i giorni di studio (sempre più dei giorni di ripasso) in proporzione al tempo libero; Apple Intelligence con minimo 2 min/pagina (1 min/slide); "Don't study on holidays" in Create e Modify; la domenica si studia ed è grigia nel calendario (rosso = festivi); eventi di tutto il giorno (vacanza) bloccano la giornata
- [x] Step K – Ritmo per densità della materia (STEM 3–7 pag/h, tecnico-applicative 10–15, discorsive 20–35; slide al 60%), scelto da Apple Intelligence o dal nome; avviso "Above the recommended load" oltre 20 / 40 / 75 pagine al giorno; l'interruttore dei festivi in Modify aggiorna subito il piano; streak = giorni consecutivi di apertura dell'app; fiocco di neve con tutte le materie congelate
- [x] Step L – "Don't study on holidays" vale per tutta l'app (sposta anche le altre materie dai festivi); se il piano diventerebbe irrealistico l'interruttore torna spento; menu "Subject type" (Automatic / STEM / Technical / Discursive) in Create e Modify
- [x] Step M – Il piano = giorni di studio (al ritmo della Study Mode e del profilo) + 2 giorni di ripasso subito dopo; i giorni che avanzano prima dell'esame sono liberi, fuori dal piano (mappa e conteggi); "Unrealistic plan" solo quando servono più giorni di quelli disponibili
- [x] Step N – Piano che si adatta: al ritmo della Study Mode se ci sta, altrimenti stretto nei giorni disponibili con avviso (irrealistico solo oltre 6 h/giorno); "Don't study on holidays" = domeniche + festivi (il sabato si studia), senza permesso Calendario; festivi calcolati per regione dell'iPhone (IT, US, GB, FR, DE, ES), nomi in inglese; Month mostra il nome del festivo
- [x] Step O – App localizzata: segue la lingua del dispositivo (inglese di base + italiano, Localizable.xcstrings e InfoPlist.xcstrings), festivi compresi
- [x] Step O.1 – Impegni del Calendario solo con la sync attiva; senza sync il mese è libero (si studia ogni giorno, tranne domeniche e festivi della regione se "Don't study on holidays" è attivo)
- [x] Step P – Massimo di ore al giorno per Study Mode (Chill 3 h, Focus 5 h, Hard 8 h; 15 h in tutto con gli altri esami: 3 esami in Hard; giornata utile 7–23): con una modalità più dura il piano accetta più ore; l'avviso suggerisce una modalità più dura e dice se il tempo è condiviso con altri esami
- [x] Step Q – Distribuzione con più esami: ogni esame si spalma su ~un mese di giorni di studio (28) in proporzione allo spazio libero; carico sostenibile di 6 h al giorno per tutti gli esami insieme, fino al massimo della Study Mode e 15 h solo se indispensabile (con avviso)
- [x] Step R – Bottone "Rebalance exams" nella Home (con almeno 2 esami attivi): ricalcola tutti gli esami dal loro stato attuale, dal più vicino, mantenendo Study Mode, tipo di materia e task completate; cambia solo la distribuzione del carico
- [x] Step S – Fumetti senza ripetizioni (Good job! → Keep going! / Nice work! / You're on a roll! → Almost there! → Amazing!); la mascotte cammina sul sentiero da un giorno all'altro (mappa completa e mini-mappa); mini-mappa a finestre continue di 4 giorni (1–4, 4–7, 7–10, ...) che scorrono a sinistra
- [x] Step T – Animazioni: sblocco del giorno (la stella sparisce con scintille → la mascotte cammina → il lucchetto successivo si apre e diventa stella con bagliore), su mini-mappa e mappa completa; banner della mappa e card di Today ad altezza fissa (niente salti); card "All tasks completed" animata; giro di luce sull'anello al 100%; streak animata (fuoco che rimbalza, numero che scorre, fuoco → fiocco di neve)
- [x] Step U – Tolta la brina di Freeze/Start Session; cambi di posa della mascotte graduali (dissolvenza morbida): saluto in Home con dondolio e poi passaggio alla posa pensierosa, sveglia ↔ dorme con Freeze / Start Session
- [x] Step V – Saluto: si muove solo la mano (MascotWaveBody + MascotWaveHand separati dall'immagine Wave); tutte le pose alla stessa grandezza (stesso cappello), piedi su una linea comune: in Home sull'anello e al centro (anche "Missed you!"), nel dettaglio sopra la barra Today/Week/Month a destra degli anelli; dissolvenza senza cambio di grandezza
- [x] Step V2 – Addormentarsi/svegliarsi più veloce (0,45 s); tolti i frame
- [x] Step V3 – Today/Week/Month: la mascotte "Comparsa" (nuovo asset, con fumetto separato ComparsaFumetto) entra da destra all'apertura con i piedi sulla barra; fumetto ovale con punta solo quando dice le frasi concordate (Freeze: mascotte con il cuscino)
- [x] Step W – Nuova logica del piano:
  - domanda "How long does it take you to study one page?" (Create e Modify): i minuti per pagina/slide/argomento sono la base del piano; tolto "Subject type" (profili STEM/tecnico/discorsivo)
  - Study Mode = durata: Chill ~28 giorni, Focus ~21, Hard ~14 ; le tre modalità danno piani diversi
  - massimo 8 h di studio al giorno sommando tutti gli esami, anche nel ripasso
  - Apple Intelligence costruisce il calendario (minuti per giorno), controllato; senza, l'algoritmo con le stesse regole
  - "Days you're away": calendario a scelta multipla in Create e Modify; niente studio in quei giorni; pallino grigio nella scheda Month
  - dal secondo esame: bilanciamento automatico con priorità all'esame più vicino, Study Mode invariate, alert che spiega cosa è cambiato
  - un solo esame Hard alla volta
  - PDF: l'app legge una copia temporanea e la cancella subito (non tiene il file)
- [x] Step W2 – Focus = 21 giorni di studio; ripasso opzionale: occupa i giorni liberi tra la fine dello studio e il giorno prima dell'esame (se non ce ne sono, niente ripasso)
- [x] Step W3 – Capitoli (PDF con indice) e argomenti del sillabus si dividono su più giorni (pezzi da 1 pagina / ~15 min): carico uniforme e mai oltre 8 h; titoli "Capitolo (2/5) · 6 pages". Apple Intelligence: istruzioni da tutor (partenza graduale, weekend più leggeri) e diagnosi nel riepilogo (solo build DEBUG)
- [x] Step X – Nuove Study Mode = ore al giorno (Chill 1h30, Focus 3h, Hard 5h; metà sabato e domenica), mai alterate; la sessione parte il più tardi possibile e arriva al giorno prima dell'esame (giorni liberi prima); "Review": alla fine (3–7 giorni, in base al materiale) o una volta a settimana (mai la domenica, + 2 giorni alla fine); i giorni di ripasso hanno le stesse ore; Today mostra "Your study plan starts on…"; prompt di Apple Intelligence: weekend più leggero per gli impegni
- [x] Step X4 – Streak da 0 al primo avvio; tolto il bottone Rebalance (il bilanciamento resta automatico); tolta la diagnosi di Apple Intelligence; "Days you're away" con spiegazione sotto il titolo e ✓; Customize Rings si apre già grande; ✓ sopra la tastiera e tastiera che si chiude scorrendo; sillabus a righe singole (Invio = riga successiva, Invio su riga vuota = fine)
- [x] Step X5 – Sessione di massimo 29 giorni; se i giorni non bastano al ritmo della Study Mode le giornate si allungano fino a 8 h (4 h nel weekend, con gli altri esami) con avviso; "Unrealistic plan" con le soluzioni (pagine massime, data d'esame, minuti per pagina, altri esami); ritmo della Study Mode sotto l'etichetta; calendario "Days you're away" alto quanto serve; niente ✓ sulla tastiera; sillabus con una riga del modulo per argomento; pagine da 0; Continue/Update in fondo alla pagina; "Planned with Apple Intelligence" scorre con la lista
- [x] Step X6 – Apple Intelligence deve usare giorni CONSECUTIVI fino al ripasso (prima poteva lasciare buchi: "Day 2 unlocks in 200h"); se il giorno dopo è lontano si mostra la data; ✓ del nome che segue il testo; streak sempre visibile (a 0 solo la fiamma); traduzioni italiane riviste
- [x] Step X7 – Il piano si crea SEMPRE, mai oltre 8 h al giorno: 29 giorni → si comincia prima → meno ripasso finale → ritmo più veloce sulle pagine (punti chiave), con avviso; niente più "riduci le pagine"
- [x] Step X8 – Studio da oggi entro 29 giorni (non più "il più tardi possibile"); ripasso 2–7 giorni subito prima dell'esame; se non ci sta: giornate fino a 8 h, poi minuti per pagina -10 % al massimo, poi avviso e piano con ciò che sta; Apple Intelligence: giorni consecutivi da oggi
- [x] Step X9 – Today: la card "All tasks completed" è sempre compatta (altezza di 3 task) e si riduce con un'animazione, così la mini mappa resta in vista
- [x] Step X11 – Comparsa: nuova mascotte intera (prima del file icone_mascotte_gae.svg, PNG trasparente ad alta risoluzione), alta 64 pt, sbuca dal bordo destro con un terzo fuori dallo schermo; fumetto in proporzione, a sinistra della mascotte all'altezza del pugno, senza coprire gli anelli
- [x] Step X14 – Animazioni a spritesheet: in Home la mascotte che legge gira le pagine (mascotte_legge_spritesheet, 6×6 = 36 frame, 12 fps, loop); senza l'immagine resta la posa ferma; con "Riduci movimento" primo frame fermo
- [x] Step X16 – Mascotte che dorme animata (mascotte_dorme_spritesheet, 6×4 = 24 frame, 12 fps) con il Freeze, in Home (grande quanto la mascotte che legge) e nella schermata della materia (piccola quanto la Comparsa)
- [x] Step X18 – Mascotte che dorme: tolte le "zzz" dello spritesheet (comparivano a scatti); le "zzz" le disegna l'app e compaiono una dopo l'altra (ciclo di 3 s)
- [x] Step X20 – Freeze nella schermata della materia: la mascotte che sbuca da destra si addormenta (mascotte_si_addormenta_spritesheet, 10×7, frame 0–38 una volta poi loop 39–62) scivolando a destra degli anelli; grandezze come prima; "zzz" dell'app. Argomento di avvio -firstLaunch per ripartire da zero nei test
- [x] Step X21 – Home con Freeze: la mascotte dorme dentro gli anelli, con il cuscino sul bordo interno dell'anello più interno (1, 2 o 3) e i piedi sopra l'anello; rimpicciolita solo se il cerchio è piccolo
- [x] Step X22 – Nuovo saluto della mascotte: spritesheet in ordine a 12 fps (senza battito dell'occhio sinistro) + respiro leggero dai piedi, ferma (niente salti); onboarding e primo saluto in Home
- [x] Step X23 – Mascotte che pensa: nuvoletta rifatta come vera nuvola (corpo + bolle tutt'intorno unite senza giunture, disegnata con Canvas), contorno nero pieno, si adatta a qualsiasi testo; animazione con animazioni native SwiftUI (spring/easeInOut): pallini uno alla volta, poi la nuvoletta con il testo, poi un respiro leggero e continuo
- [x] Step X24 – Rifatta meglio la punta del laccio giallo della mascotte che pensa (MascotThinkingBody): ricostruita usando la vera posizione del bordo reale (non più una forma a occhio), con la stessa sfumatura chiaro/scuro delle altre code e una chiusura arrotondata e morbida, non più un pallino né una punta a cuneo
- [x] Step X25 – Mascotte che pensa sostituita con lo spritesheet originale (laccio mai tagliato), reso trasparente e ingrandito 4× con filtro anti-rumore e nitidezza (bilateral + unsharp); frame 0–25 una volta (pallini poi nuvoletta), loop 26–49 già vivo di suo; il testo si scrive sopra la nuvoletta in dissolvenza
- [x] Step X26 – Mascotte che pensa: qualità migliorata nettamente. I contorni veri (neri/blu scuro) vengono riconosciuti e rinforzati fino al nero pieno (prima erano grigiastri e sfocati), i colori di riempimento sono più saturi e contrastati, e uno smoothing che rispetta i bordi toglie il rumore/sgranatura dell'ingrandimento prima della nitidezza finale
- [x] Step X27 – Mascotte che pensa rifatta da capo come spritesheet disegnato dall'app (non più l'upload a bassa risoluzione): corpo nitido (MascotThinkingBody, laccio giallo corretto) + due pallini e una nuvoletta vettoriali (unione di cerchi con alone nero, sempre nitidi a ogni dimensione). La nuvoletta si gonfia man mano dal basso verso l'alto dopo i due pallini (18 frame di apertura), poi il corpo respira in loop (24 frame) tenendo nuvoletta e pallini fermi; il testo appare in dissolvenza solo a nuvoletta già completa
- [x] Step X28 – Nuvoletta della mascotte che pensa resa simmetrica e regolare (cerchi disposti in cerchio con passo costante, non più a mano libera/storti), come una vera nuvoletta da fumetto
- [x] Step X29 – Nuvoletta rifatta ancora meglio: meno gobbe ma più grandi e ovale allungata (come una vera nuvoletta da fumetto di riferimento), niente più "a fiore"; resta animata come prima (pallini, crescita della nuvoletta, respiro continuo del corpo)
- [x] Step X30 – Mascotte "bentornato" (dopo un giorno di assenza): corretto il PNG che era tagliato su tutti e 4 i lati fin dall'origine del progetto (punta del cappello, i due angoli della falda, il laccio giallo e la punta delle scarpe). Ricostruiti i contorni reali usando i pixel non tagliati vicini (curve interpolate per il laccio, estrapolazione lineare per gli angoli del cappello), senza inventare nulla; aggiornate le metriche della mascotte per la nuova dimensione dell'immagine
- [x] Step X31 – L'app si chiama **iPlan** (nome sotto l'icona e nei testi) e la mascotte si chiama **Kappy**: nell'onboarding e nel saluto della Home si presenta con il fumetto "Ciao, io sono Kappy!". Avviso "Apple Intelligence sta creando il piano" in Liquid Glass (vetro di iOS 26, materiale traslucido sulle versioni precedenti) invece della card bianca. Schermata della materia (Today/Week/Month): mascotte più grande (≈88 pt invece di 64, si adatta alla larghezza dello schermo), tutta visibile tra gli anelli e il bordo, con il fumetto proporzionato sopra di lei che non copre mai gli anelli; la mascotte che si addormenta ha la stessa grandezza e lo stesso punto (stesso centro e stessa linea dei piedi), quindi con Freeze/Start Session non si sposta più (spritesheet verificato: il corpo resta centrato in tutti i frame, nessuna modifica necessaria). Pulizia: eliminati ModelDebugView, PlannerDebugView, `Color.hexValue`, colori e funzioni non usati; un'unica funzione per le animazioni "apertura + loop"
- [x] Step X32 – La conferma di "Delete Subject" è agganciata al tasto stesso (compare dal tasto, non più sopra la barra Today/Week/Month); in Today la codina del fumetto della mascotte va verso destra; saluto "Ciao, io sono Kappy!" (onboarding e Home): il fumetto sta accanto alla mascotte, a sinistra, e la mascotte si sposta a destra (non la copre più); "Create your study plan!" (e i titoli di Modifica/Ricostruisci) piccolo nella barra, così in italiano non si taglia; icona e colore spostati sotto la sezione giorni di assenza / festivi / calendario
- [x] Step X33 – Preview "Primo avvio (da zero)" in RootView: cancella nome e onboarding e parte senza materie, per rivedere tutto il percorso dall'inizio
- [x] Step X34 – Fumetto della mascotte in Today ridisegnato pulito (vettoriale, contorno uniforme, alta risoluzione 1272×964): stessa nuvoletta ovale, codina in basso a sinistra che scende curva verso destra come nel disegno
- [x] Step X35 – Tour guidato con Kappy dopo il benvenuto (Tutorial.swift): Home → "+" per creare il piano; nel modulo Kappy spiega le sezioni una per una (nome e data, materiale e tempo per pagina, modalità d'esame/studio/ripasso, giorni di assenza/festivi/calendario, icona e colore, Continue) illuminandole; poi la fiamma della streak, l'anello da toccare, Today/Week/Month, Modify Session, Freeze Session, la mappa (scorrendo giù) e la mappa a tutto schermo con Kappy che avanza fino all'esame. Elemento illuminato con il resto scurito; "Skip tour" sempre disponibile. Nel modulo icona e colore restano le ultime sezioni (prima di Continue)
- [x] Step X36 – Today: finito un giorno, il successivo si sblocca sempre dopo 12 h (non più legato alla data del piano, che a volte faceva aspettare 15 h e nascondeva Skip); "Skip" sblocca subito ma si usa una sola volta al giorno. Tour di Kappy: nuovo passo che spiega lo sblocco dopo 12 h e Skip. Benvenuto e tour solo al primissimo avvio: se l'app si chiude a metà, alla seconda apertura non compaiono più. Anello in Week: percentuale delle task della settimana mostrata (più bassa di Today finché la settimana non è finita)
- [x] Step X37 – Icona dell'app: Kappy che legge (dal file Gemini.pdf), 1024×1024 su fondo bianco, senza cornice (la forma arrotondata la mette iOS)
- [x] Step X38 – Tour nel modulo "Create your study plan!": tutto scurito tranne il riquadro della sezione spiegata (bordo bianco che pulsa); fuori non si tocca e non si scorre niente, dentro si compila. Avanti/Indietro portano la sezione al centro dello schermo (non più in cima); alla fine si illumina Continua e Kappy dice di toccarlo
- [x] Step X39 – Tour del modulo: il riquadro non scivola più dietro alla pagina (sparisce mentre si scorre e ricompare in dissolvenza sulla nuova sezione, con il bordo che pulsa come nel dettaglio); il fumetto di Kappy sta sopra o sotto il riquadro, mai sopra, così Continue si può toccare; più spazio in fondo per portare al centro anche le ultime sezioni
- [x] Step X40 – Tour del modulo: il fumetto di Kappy torna fisso in basso per tutte le sezioni, senza animazioni; solo all'ultimo passo compare (senza animazione) sopra il tasto Continue, così si può toccare. Il bordo bianco attorno al riquadro ora pulsa davvero, come nel dettaglio
- [x] Step X41 – Tour del modulo: fumetto di Kappy sempre in basso, anche per Continue (la pagina scorre e il tasto resta libero); con Avanti/Indietro il riquadro passa subito alla nuova sezione e la pagina la porta al centro, senza pause
- [x] Step X42 – Tour del modulo: passaggio tra le sezioni più fluido (il riquadro scivola sulla nuova sezione mentre la pagina scorre, il bordo ricompare in dissolvenza); per Continue la pagina non scende più oltre il tasto (si ferma appena sopra il fumetto)
- [x] Step X43 – Tour: il riquadro non scivola più tra le sezioni: passa alla sezione nuova e lì compare il bordo bianco; la pagina scorre in modo morbido insieme alla selezione; lo stesso bordo che "respira" (stesso ritmo, sempre in fase) su ogni elemento illuminato del tour (+, fiamma, anello, Today/Week/Month, card, Modify, Freeze, mappa, sezioni del modulo)
- [x] Step X44 – Tour: nuovi passi per Customize Rings in Home (colore, nome e simbolo dell'anello) e per il libro in alto a destra nel dettaglio (il piano di studi creato). "Created with Apple Intelligence" con il logo colorato in Review Your Plan e in Your Study Plan, solo se il piano l'ha fatto Apple Intelligence (salvato sulla materia); senza Apple Intelligence nessuna scritta
- [x] Step X45 – Esame: il giorno dell'esame in Today la task del giorno è "Exam: <materia>" con la spunta; spuntata, la card diventa "Esame fatto!" con la coppa (qui arriverà l'animazione della mascotte con il trofeo). Mappa completa e mini mappa: la coppa sta subito dopo l'ultimo giorno di studio (il giorno prima dell'esame o quello in cui si è finito prima); spuntato l'esame la mascotte salta direttamente sulla coppa, anche se mancavano giorni
- [x] Step X46 – Premio di fine sessione: spuntata l'ultima task dell'ultimo giorno del piano compare a tutto schermo la coppa con Kappy che esulta, coriandoli e "Ce l'hai fatta!" (StudyCompleteCelebration). La spunta dell'esame resta: la mascotte salta sul trofeo della mappa
- [x] Step X47 – Mappe: la coppa sta sull'ultimo giorno di studio (con "Day N", senza nodo né scritta "Exam"); mentre la mascotte ci arriva la coppa resta. "You did it!" in Liquid Glass come gli avvisi di caricamento; toccando Continue l'anello di quell'esame si elimina da solo e si torna alla Home
- [x] Step X48 – Modalità scura per tutta l'app: ogni colore della palette ha la sua versione scura (stessi toni, un po' più scuri), sfondi grigio-blu scuri non neri, card grigio scuro; i colori delle materie (anelli, card di Today, barre di Week, Month) diventano automaticamente un po' più scuri e meno accesi; mappa con cielo blu notte, nuvole, sentiero e pallini scuri; AccentColor con variante scura; preview "With subjects – dark"
- [x] Step X49 – Sillabus: un unico campo di testo che si allunga a ogni a capo; si può incollare tutto il sillabus del corso o scrivere gli argomenti a mano. Gli argomenti si riconoscono da soli (righe, punti elenco •, ";"; numeri e trattini iniziali tolti) e sotto compare "N argomenti trovati"
- [x] Step X50 – Sillabus a moduli: il testo incollato viene diviso in moduli ("Modulo 1 – …", "Module", "Unità", "Capitolo", "Week"…) e ogni modulo nei suoi argomenti (la descrizione divisa alle virgole, non dentro le parentesi); il titolo del corso prima del primo modulo è ignorato. Le ore di lezione scritte nei moduli ("12 ore") pesano il tempo: la domanda diventa "quanto ci metti a studiare un'ora di lezione?" (1 h di partenza). Ogni argomento è una task ("Modulo 1 · …"), così i moduli si dividono da soli su più giorni. Sotto il campo: "N moduli · M argomenti trovati"
- [x] Step X51 – Il piano copre sempre tutto il periodo: dal giorno in cui viene creato al giorno prima dell'esame (tolto il tetto dei 29 giorni). Il materiale (pagine, sillabus, PDF, slide) si divide su tutti i giorni di studio in proporzione al tempo di ogni giorno (weekend la metà); la Study Mode diventa il massimo di ore al giorno ("Fino a 3h al giorno"). Apple Intelligence riceve tutti i giorni e deve usarli tutti
- [x] Step X52 – Fumetto di Today/Week/Month ridisegnato: codina sul lato sinistro della nuvoletta, rivolta verso destra, larga e con gli angoli netti come l'originale; quando sparisce si dissolve rimpicciolendo verso destra (verso la mascotte), non più verso gli anelli
- [x] Step X53 – Fumetto di Today/Week/Month: punta della codina appuntita come nell'originale
- [x] Step X54 – Fumetto di Today/Week/Month: la nuvoletta disegnata dall'utente (codina a sinistra verso destra), sfondo trasparente e bordo più spesso come le altre nuvolette; proporzioni e posizione del testo adattate
- [x] Step X55 – Mascotte che pensa: di nuovo lo spritesheet dell'utente (10 × 5, 50 frame, alta risoluzione), con la nuvoletta e i pallini bianchi dentro (anche in modalità scura). Corretto un bug: l'image set si chiamava diversamente dallo spritesheet, quindi l'app non lo trovava e mostrava la mascotte ferma; ora si chiama mascotte_pensa_spritesheet come nel codice
- [x] Step X56 – Mascotte che pensa: la scritta fa parte della nuvoletta (blu scuro come il disegno, carattere arrotondato, più piccola e ben dentro il bianco, segue la nuvoletta frame per frame); mascotte e nuvoletta insieme centrate sullo schermo
- [x] Step X57 – Mascotte che pensa: valori del file mascotte_pensa_spritesheet.json dell'utente (50 frame 10 × 5, 12 fps, intro 26 + loop 24, area del testo 0.57/0.09/0.361/0.328, cappello 0.51, centro 0.298, piedi 0.958): la mascotte torna al centro
- [x] Step X58 – Mascotte che pensa: nuovo spritesheet dell'utente in alta risoluzione (6400 × 2440, frame 640 × 488, sfondo trasparente, nuvoletta con contorno #111111 da 7 px e interno bianco). Testo nello stesso nero del contorno, arrotondato e in grassetto, centrato nell'area libera del JSON (bubble_text_area)
- [x] Step X59 – Mascotte che pensa: nuovo spritesheet dell'utente (contorno #111111 da 6 px) con i valori del nuovo JSON; la scritta usa l'area del JSON con un margine dalle gobbe e segue la nuvoletta che respira su e giù nel loop. Home senza esami: mascotte e nuvoletta centrate in orizzontale e in verticale su tutto lo schermo
- [x] Step X60 – Home senza esami: il saluto della mascotte è più breve (circa 2 s, 2 oscillazioni della mano) e poi passa alla mascotte che pensa; nel fumetto solo "Ciao!" (la presentazione "Ciao, io sono Kappy!" resta nel benvenuto)

## Da fare
- [ ] Animazione della coppa nel giorno dell'esame; dopo l'animazione l'anello della materia si cancella in automatico
- [ ] Altre animazioni proposte (da decidere): nuovo esame che entra negli anelli, mascotte che "respira", salto della mascotte con Skip
- [x] Step X2 – Benvenuto a tutto schermo al primo avvio (nome dell'app, cosa fa) + nome dell'utente con Skip
- [x] Step X3 – Home: "Ciao, <nome>" con la matita per modificare il nome
- [ ] Logo dell'app nell'onboarding
- [ ] Altre lingue (es. spagnolo, francese, tedesco) nel catalogo Localizable.xcstrings

## Step X61 — Saluto che diventa la mascotte che pensa (Home vuota)
- Nuovo imageset `mascotte_saluto_a_pensa_spritesheet` (6×3, 17 frame 640×488, 12 fps) e `SpriteSheet.waveToThink`.
- Home senza anelli: un'unica animazione continua saluto → mano giù → saltello → pensa, poi `mascotte_pensa` dal frame 0 (niente più dissolvenza tra due pose).
- Stesse misure della mascotte che pensa (hatWidth 0.51, centerX 0.298, feetY 0.958) e stesso spostamento di centratura: l'ultimo frame del saluto coincide con il primo della mascotte che pensa.
- Fumetto "Hi!" a destra della mascotte, solo mentre la mano è su (frame 0–10), poi si chiude.
- Il saluto c'è solo appena finito il benvenuto; con "Riduci movimento" la mascotte pensa subito.
- Rimossa l'oscillazione della mano fatta a codice nella Home (`waveAngle`).

## Step X62 — Mascotte ferma animata
- Nuovo imageset `mascotte_ferma_spritesheet` (6×6, 36 frame 600×600, 12 fps, loop) e `SpriteSheet.idle` (cappello 400 px centrato, piedi a 590 px).
- La posa Idle ora è animata ovunque: Home con anelli, card del tour, mappa dei progressi (grande e mini mappa in Today).
- Freeze sulla mappa: la mascotte resta ferma sul primo frame (`MascotView.isAnimated`, `MascotWalker.isFrozen`) e mantiene i suoi colori; diventano grigi solo sfondo, nuvole, sentiero e giorni.

## Step X63 — Piedi della mascotte sempre davanti al pallino
- Sulla mappa il passaggio camminata ↔ ferma è istantaneo (`MascotView.fadesBetweenPoses = false`): con la dissolvenza i piedi diventavano trasparenti e il pallino si vedeva attraverso.
- `MascotWalker` con `.zIndex(1)` nella mappa grande e nella mini mappa di Today.

## Step X64 — Mascotte centrata nel caricamento, fumetto del saluto senza pallino
- `MascotView.thinkingCenteringOffset(height:)` condiviso: usato in Home vuota e ora anche nel riquadro "Apple Intelligence is creating your plan" (mascotte + nuvoletta centrate).
- Fumetto "Hi!" della Home: il fumetto disegnato (ComparsaFumetto, specchiato), largo circa 3/4 dell'altezza della mascotte, con la codina che punta al cappello; tolto il pallino.
- Onboarding: anche "Hi, I'm Kappy!" usa il fumetto disegnato, in proporzione alla mascotte, senza pallino.

## Step X65 — Fumetto del benvenuto a destra
- Onboarding: "Hi, I'm Kappy!" ora sta a destra della mascotte (la mano che saluta è a sinistra), fumetto specchiato con la codina verso l'angolo destro del cappello.

## Step X66 — Fumetto del benvenuto di nuovo a sinistra
- Onboarding: "Hi, I'm Kappy!" a sinistra della mascotte, fumetto disegnato con la codina in basso a destra verso Kappy, senza pallino (il fumetto "Hi!" della Home resta a destra).

## Step X67 — Fumetto del benvenuto più piccolo e più in alto
- "Hi, I'm Kappy!": larghezza 0.72 × altezza della mascotte (prima 1.05) e alzato di 0.22 × altezza, con la codina all'altezza del cappello.

## Step X68 — Fumetto del benvenuto vicino a Kappy, insieme centrato
- "Hi, I'm Kappy!": larghezza 0.85 × altezza, in alto a sinistra sopra la mano, con la punta della codina accanto al cappello (overlay, non più HStack).
- L'insieme fumetto + Kappy è centrato (dal bordo sinistro del fumetto alla fine del disegno); lo spazio sopra è riservato nel layout.

## Step X69 — Mascotte che compare animata
- Nuovo imageset `mascotte_respira_spritesheet` (6×6, 36 frame 640×640, 12 fps, loop: respiro e battito di ciglia) e `SpriteSheet.comparsa`.
- Schermata della materia: la mascotte che entra da destra ora è animata, con la stessa grandezza (disegno largo come la vecchia immagine "Comparsa") e i piedi sulla stessa linea; resta l'entrata da destra e il fumetto sopra. "Comparsa" resta solo come riserva.

## Step X70 — La mascotte si sveglia (Start Session)
- Nuovo imageset `mascotte_si_sveglia_spritesheet` (10×3, 29 frame 600×600, 12 fps, una volta) e `SpriteSheet.wakeUp`.
- Schermata della materia (Today): premendo Start Session dopo un Freeze la mascotte che dorme si sveglia (`WakeUpMascot`), poi torna quella che respira. Il primo frame coincide con la mascotte che dorme, l'ultimo con il primo frame di quella che respira (stessa grandezza, centro e piedi).
- Con "Riduci movimento" si passa subito alla mascotte sveglia.

## Step X71 — "Si addormenta" ad alta risoluzione
- Spritesheet `mascotte_si_addormenta_spritesheet` sostituito con la versione 600×600 (10×7, 63 frame): stessa tela della sveglia, frame 0 = ultimo della sveglia, loop = primo della sveglia.
- `DetailMascotLayout`: misure del sonno uguali a quelle della sveglia (larghezza 461/600, centro 0.514, piedi 0.982).
- Tolte le "zzz" disegnate dall'app sopra il loop: ora sono nello spritesheet.

## Step X72 — Kappy con la coppa
- Nuovo imageset `mascotte_coppa_spritesheet` (10×5, 42 frame 600×600, 12 fps): frame 0–17 una volta (saltello), poi loop 18–41 (luccichii). `SpriteSheet.trophy`, `TrophyMascot`.
- "You did it!": al posto dell'icona della coppa + Kappy che esulta ora c'è Kappy animato con la coppa (alto 160 pt), con lo stesso ingresso a molla. Con "Riduci movimento" resta fermo.

## Step X73 — L'anello dell'esame finito sparisce con un'animazione
- Anello Week: resta com'è anche quando sei indietro (deciso). Giorni di ripasso: vanno bene così.
- "Continue" nel premio: la schermata della materia non elimina più subito la materia. Toglie gli eventi dal Calendario, scrive la chiave in `RingRemoval` (UserDefaults "ringToRemove") e torna alla Home.
- Home (`removeFinishedRing`): dopo 0,45 s l'anello si riavvolge fino all'icona (0,8 s), si restringe e svanisce (0,4 s); poi la materia viene eliminata e gli altri anelli si allargano con una molla. Se l'app si chiude a metà, l'anello viene tolto alla riapertura della Home.
- Anelli della Home con id stabile (`calendarKey`, non l'indice). `RingData.isRemoving`. Con "Riduci movimento" l'anello svanisce e basta.

## Step X74 — Scomparsa dell'anello con il giro di luce
- `RingRemoval.style`: `.closeWithSweep` (predefinito) = l'anello si chiude al 100%, fa il giro di luce come in Today, poi svanisce allargandosi appena (circa 2 s); `.unwind` = si riavvolge fino a zero e poi svanisce (Step X73). Si cambia con una riga.
- La Home aspetta `RingRemoval.duration` prima di eliminare la materia.

## Step X75 — Scomparsa dell'anello come la chiusura di Today
- L'anello dell'esame finito ora ripete la chiusura degli anelli di Today: riparte da vuoto e si riempie fino al 100% (1 s), giro di luce con vibrazione (1 s), pausa (0,3 s), poi svanisce allargandosi appena (0,45 s). Tolto lo stile "unwind".
- La Home parte 0,6 s dopo il ritorno (si vede tutta l'animazione) e avvia l'eliminazione una volta sola anche se onAppear e onChange arrivano insieme; l'anello parte anche se viene ricreato già "in eliminazione".

## Step X76 — Giro di luce in Home prima che l'anello sparisca (guidato dalla Home)
- Prima l'animazione partiva dall'interno dell'anello (onChange) e in pratica non si vedeva: l'anello spariva e basta.
- Ora la Home guida tutto con valori passati all'anello dentro `withAnimation`: `RingData.removalSweep` (giro di luce) e `removalFade` (dissolvenza); `isRemoving` evita il giro automatico doppio.
- Sequenza dopo "Continue": Home visibile (0,6 s) → anello pieno al 100% (0,6 s) → giro di luce come in Today con vibrazione (1 s) → pausa (0,35 s) → svanisce allargandosi (0,45 s) → materia eliminata, gli altri anelli si allargano.

## Step X77 — Giro di luce: anello d'addio con le sue animazioni
- Il giro di luce guidato dalla Home (X76) non partiva. Ora l'anello dell'esame finito viene sostituito da `FarewellRing`: una vista nuova che in onAppear fa lo stesso giro di luce di SingleRing (lo stesso codice degli anelli di Today), una pausa e poi svanisce allargandosi. Tempi in `RingRemoval` (lead 0,3 · giro 1 · pausa 0,35 · dissolvenza 0,45 s).
- La Home imposta solo quale anello sta sparendo, aspetta `RingRemoval.duration` ed elimina la materia.
- Nuova preview "Esame finito: giro di luce" in ConcentricRingsView.swift per provarla senza rifare tutto il piano.

## Step X78 — Animazioni della Home riaccese, avviso "bilanciamento"
- Causa trovata (dalla registrazione): RootView aveva `.transaction { $0.animation = nil }` su tutta la Home, che spegneva ogni animazione (giro di luce, dissolvenza, allargamento degli anelli). Ora vale solo nel passaggio benvenuto → Home: `.transaction(value: showOnboarding)`.
- Creazione del piano: dopo "Continue" nel riepilogo, con più esami, l'avviso dice "We're balancing your plan" / "Stiamo bilanciando il tuo piano" e il fumetto "Balancing your days…" / "Bilancio i tuoi giorni…" (`PlanningOverlay(isBalancing:)`), invece di ripetere "Apple Intelligence is creating your plan".

## Step X79 — La tastiera si chiude
- `hideKeyboard()` (PlanInputs.swift) e tasto "Done" sopra la tastiera in Create Plan e nel piano (tastierino numerico delle pagine e syllabus non hanno Invio).
- Tour del modulo: la tastiera si chiude a ogni "Next", "Indietro" e "Skip tour", e quando si preme "Continue"; resta anche la chiusura scorrendo.

## Step X80 — Due toni per ogni colore della materia
- `SubjectPalette.tone(for:)`: ogni colore ha un tono `ring` brillante (anelli, pallini, barre, mappa, scelta del colore) e un tono `fill` più scuro (riquadri con testo bianco e testo colorato, contrasto col bianco ≥ 4,5). Gli id salvati (`colorHex`) non cambiano: le materie esistenti si aggiornano da sole.
- `Color.subject(hex)` = tono brillante; nuovo `Color.subjectFill(hex)` = tono scuro, usato in: riquadro task di Today, bottoni Modify/Freeze, riquadro e giorno di Week, conto alla rovescia e giorno d'esame in Month, Study Plan, riepilogo del piano, icona scelta in Create Plan, capsula selezionata in Customize Rings.
- Celeste 3CCFEA/0F7F96 · Arancione FF8A1F/C25100 · Blu 3D8BFF/2563EB · Verde 2DCB75/15803D · Viola 8B5CF6/6D28D9 · Rosa F2449A/BE1E6E.

## Step X81 — Niente etichetta Apple Intelligence, stesse icone di Customize Rings
- Tolto `AppleIntelligenceBadge` (logo + "Created with Apple Intelligence") dal riepilogo del piano e da Study Plan.
- Avviso di creazione: "Kappy is creating your plan" / "Kappy sta creando il tuo piano" (bilanciamento invariato).
- Create Plan: icone = `SubjectPalette.quickIcons` nello stesso ordine e stile di Customize Rings, più "+" che apre `IconPickerSheet` (ora condiviso); un'icona scelta dal "+" prende il posto dell'ultima. Icona predefinita: la prima (atom).
- Onboarding: la riga "Helped by Apple Intelligence" è rimasta (da decidere).

## Step X82 — Cerchi dei colori più grandi, riga piena
- Create Plan e Customize Rings: cerchi dei colori da 40 pt, ognuno al centro della sua parte di riga (`frame(maxWidth: .infinity)`), così la riga è piena fino in fondo.

## Versione definitiva — iPlan
- Progetto rinominato da Prova2 a iPlan: cartelle `iPlan/` e `iPlan.xcodeproj`, file `iPlanApp.swift` (`struct iPlanApp`), target e prodotto `iPlan.app`, bundle id `gaetanomolisso.com.iPlan`, indirizzo degli eventi nel Calendario `iplan://subject/<chiave>`.
- Tolti i dati utente di Xcode (xcuserdata), che contenevano il vecchio nome dello schema.
- Pulizia: rimossa una costante non più usata (`comparsaFeetY`), aggiunto `import UIKit` dove si usano immagini UIKit.
