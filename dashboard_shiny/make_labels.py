# -*- coding: utf-8 -*-
# Genere le dictionnaire de libelles de donnees (maladies, types de modele, statuts...) et l'insere dans app.R
# entre les marqueurs "## >>> LABELS" et "## <<< LABELS". Usage : python make_labels.py  (dans dashboard_shiny/)
# Traductions PROVISOIRES : a relire par des locuteurs natifs. Cle = valeur telle qu'elle figure dans les donnees (ou cle anglaise de l'interface).
import re, sys
L = ["en","fr","pt","es","ar","sw"]
# (cle, en, fr, pt, es, ar, sw) ; fr=None => identique a la cle
D = []
def add(key, en, fr, pt, es, ar, sw): D.append((key, en, fr, pt, es, ar, sw))
# --- maladies (pathogen_v2)
for r in [
("VIH/sida","HIV/AIDS",None,"VIH/sida","VIH/sida","فيروس نقص المناعة البشرية/الإيدز","VVU/UKIMWI"),
("Paludisme","Malaria",None,"Malária","Paludismo","الملاريا","Malaria"),
("COVID-19","COVID-19",None,"COVID-19","COVID-19","كوفيد-19","UVIKO-19"),
("Non précisé (infectieux générique)","Unspecified (generic infectious)",None,"Não especificado (infecioso genérico)","No especificado (infeccioso genérico)","غير محدد (مرض معدٍ عام)","Haijabainishwa (maambukizi ya jumla)"),
("Tuberculose","Tuberculosis",None,"Tuberculose","Tuberculosis","السل","Kifua kikuu"),
("Ebola / filovirus","Ebola / filovirus",None,"Ebola / filovírus","Ébola / filovirus","إيبولا / فيروسات فيلو","Ebola / filovirus"),
("Hépatites","Hepatitis",None,"Hepatites","Hepatitis","التهابات الكبد","Homa ya ini"),
("Fièvre de la vallée du Rift","Rift Valley fever",None,"Febre do Vale do Rift","Fiebre del Valle del Rift","حمى الوادي المتصدع","Homa ya Bonde la Ufa"),
("Schistosomiase","Schistosomiasis",None,"Esquistossomose","Esquistosomiasis","البلهارسيا","Kichocho"),
("Grippe","Influenza",None,"Gripe","Gripe","الإنفلونزا","Mafua (influenza)"),
("Choléra","Cholera",None,"Cólera","Cólera","الكوليرا","Kipindupindu"),
("Mpox","Mpox",None,"Mpox","Mpox","جدري القردة (Mpox)","Mpox"),
("Trypanosomiase","Trypanosomiasis",None,"Tripanossomíase","Tripanosomiasis","داء المثقبيات","Ugonjwa wa kusinzia (trypanosomiasis)"),
("Lassa","Lassa fever",None,"Febre de Lassa","Fiebre de Lassa","حمى لاسا","Homa ya Lassa"),
("Typhoïde","Typhoid",None,"Febre tifoide","Fiebre tifoidea","حمى التيفوئيد","Homa ya matumbo (typhoid)"),
("Helminthiases","Helminthiases",None,"Helmintíases","Helmintiasis","داء الديدان الطفيلية","Minyoo (helminthiasis)"),
("Méningite","Meningitis",None,"Meningite","Meningitis","التهاب السحايا","Homa ya uti wa mgongo (meningitis)"),
("Dengue","Dengue",None,"Dengue","Dengue","حمى الضنك","Dengue"),
("Rougeole","Measles",None,"Sarampo","Sarampión","الحصبة","Surua"),
("Polio","Polio",None,"Poliomielite","Poliomielitis","شلل الأطفال","Polio"),
("Leishmaniose","Leishmaniasis",None,"Leishmaniose","Leishmaniasis","الليشمانيات","Leishmaniasis"),
("Rage","Rabies",None,"Raiva","Rabia","داء الكلب","Kichaa cha mbwa"),
("Fièvre jaune","Yellow fever",None,"Febre amarela","Fiebre amarilla","الحمى الصفراء","Homa ya manjano"),
("Chikungunya","Chikungunya",None,"Chikungunya","Chikungunya","شيكونغونيا","Chikungunya"),
("Zika","Zika",None,"Zika","Zika","زيكا","Zika"),
("Résistance antimicrobienne","Antimicrobial resistance",None,"Resistência antimicrobiana","Resistencia a los antimicrobianos","مقاومة مضادات الميكروبات","Usugu wa vimelea dhidi ya dawa"),
("Peste","Plague",None,"Peste","Peste","الطاعون","Tauni"),
("HPV","HPV",None,"HPV","VPH","فيروس الورم الحليمي البشري","HPV"),
("Fièvre CCHF","Crimean-Congo haemorrhagic fever (CCHF)",None,"Febre hemorrágica da Crimeia-Congo (CCHF)","Fiebre hemorrágica de Crimea-Congo (CCHF)","حمى القرم والكونغو النزفية","Homa ya Crimea-Kongo (CCHF)"),
("VRS","RSV",None,"VSR","VRS","الفيروس المخلوي التنفسي","RSV"),
("Infections respiratoires","Respiratory infections",None,"Infeções respiratórias","Infecciones respiratorias","عدوى الجهاز التنفسي","Maambukizi ya njia ya hewa"),
("Filariose lymphatique","Lymphatic filariasis",None,"Filariose linfática","Filariasis linfática","داء الفيلاريات اللمفي","Matende na busha (filariasis)"),
("Coqueluche","Whooping cough",None,"Tosse convulsa","Tos ferina","السعال الديكي","Kifaduro"),
("Onchocercose","Onchocerciasis",None,"Oncocercose","Oncocercosis","داء كلابية الذنب","Onchocerciasis (upofu wa mto)"),
("Anthrax","Anthrax",None,"Antraz","Ántrax","الجمرة الخبيثة","Kimeta (anthrax)"),
("Diphtérie","Diphtheria",None,"Difteria","Difteria","الخناق (الدفتيريا)","Dondakoo (diphtheria)"),
("Trachome","Trachoma",None,"Tracoma","Tracoma","التراخوما","Trakoma"),
# --- classes de modeles
("Compartimental / mécaniste","Compartmental / mechanistic",None,"Compartimental / mecanicista","Compartimental / mecanicista","حُجيري / آلي (ميكانيكي)","Vyumba / kimekanika"),
("Séries temporelles / prévision","Time series / forecasting",None,"Séries temporais / previsão","Series temporales / pronóstico","السلاسل الزمنية / التنبؤ","Mfululizo wa muda / utabiri"),
("Apprentissage automatique / IA","Machine learning / AI",None,"Aprendizagem automática / IA","Aprendizaje automático / IA","التعلم الآلي / الذكاء الاصطناعي","Kujifunza kwa mashine / AI"),
("Simulation / scénarios","Simulation / scenarios",None,"Simulação / cenários","Simulación / escenarios","المحاكاة / السيناريوهات","Uigaji / hali dhahania"),
("Agent / individu-centré","Agent-based / individual-based",None,"Baseado em agentes / individual","Basado en agentes / individuos","قائم على الوكلاء / الأفراد","Msingi wa wakala / mtu mmoja mmoja"),
("Économique / décisionnel","Economic / decision-analytic",None,"Económico / decisório","Económico / de decisión","اقتصادي / داعم للقرار","Kiuchumi / uamuzi"),
("Régression / prédiction statistique","Regression / statistical prediction",None,"Regressão / previsão estatística","Regresión / predicción estadística","الانحدار / التنبؤ الإحصائي","Rejeshi / utabiri wa kitakwimu"),
("Phylodynamique / génomique","Phylodynamic / genomic",None,"Filodinâmica / genómica","Filodinámica / genómica","الديناميات التطورية / الجينومية","Filodainamiki / jenomiki"),
("Spatial / cartographie du risque","Spatial / risk mapping",None,"Espacial / mapeamento do risco","Espacial / mapeo del riesgo","مكاني / رسم خرائط المخاطر","Anga / ramani ya hatari"),
("Projection de charge / tendances","Burden projection / trends",None,"Projeção da carga / tendências","Proyección de la carga / tendencias","توقع العبء / الاتجاهات","Makadirio ya mzigo / mielekeo"),
# --- portee geographique
("national","National",None,"Nacional","Nacional","وطني","Kitaifa"),
("régional/continental","Regional/continental",None,"Regional/continental","Regional/continental","إقليمي/قاري","Kikanda/bara"),
("multi-pays","Multi-country",None,"Vários países","Varios países","متعدد البلدان","Nchi nyingi"),
("mondial","Global",None,"Mundial","Mundial","عالمي","Ulimwenguni"),
# --- realisation
("non applicable","Not applicable",None,"Não aplicável","No aplicable","لا ينطبق","Haihusiki"),
("en attente (année cible future)","Pending (future target year)",None,"Pendente (ano-alvo futuro)","Pendiente (año objetivo futuro)","قيد الانتظار (سنة مستهدفة مستقبلية)","Inasubiri (mwaka lengwa wa baadaye)"),
("à vérifier (année cible atteinte)","To verify (target year reached)",None,"A verificar (ano-alvo atingido)","Por verificar (año objetivo alcanzado)","للتحقق (بلوغ السنة المستهدفة)","Ya kuthibitishwa (mwaka lengwa umefika)"),
# --- carte preuves/verification (cles anglaises)
("1 Target in the future: to verify later","1 Target in the future: to verify later","1 Cible dans le futur : à vérifier plus tard","1 Alvo no futuro: a verificar mais tarde","1 Objetivo en el futuro: por verificar más adelante","1 هدف مستقبلي: للتحقق لاحقًا","1 Lengo la baadaye: kuthibitishwa baadaye"),
("2 Target year reached: verify now","2 Target year reached: verify now","2 Année cible atteinte : à vérifier maintenant","2 Ano-alvo atingido: verificar agora","2 Año objetivo alcanzado: verificar ahora","2 بلوغ السنة المستهدفة: تحقق الآن","2 Mwaka lengwa umefika: thibitisha sasa"),
("3 No target year: not time-bound","3 No target year: not time-bound","3 Pas d'année cible : non daté","3 Sem ano-alvo: sem prazo","3 Sin año objetivo: sin plazo","3 بلا سنة مستهدفة: غير مرتبط بزمن","3 Hakuna mwaka lengwa: haina muda"),
# --- leadership
("Led from Africa (first or last author)","Led from Africa (first or last author)","Menées depuis l'Afrique (premier ou dernier auteur)","Lideradas a partir de África (primeiro ou último autor)","Lideradas desde África (primer o último autor)","بقيادة أفريقية (المؤلف الأول أو الأخير)","Zinazoongozwa kutoka Afrika (mwandishi wa kwanza au wa mwisho)"),
("African co-author only","African co-author only","Coauteur africain seulement","Apenas coautor africano","Solo coautor africano","مؤلف مشارك أفريقي فقط","Mwandishi mwenza wa Afrika pekee"),
("No African affiliation","No African affiliation","Aucune affiliation africaine","Nenhuma afiliação africana","Ninguna afiliación africana","بلا انتماء أفريقي","Hakuna uhusiano wa Afrika"),
("Unknown","Unknown","Inconnu","Desconhecido","Desconocido","غير معروف","Haijulikani"),
# --- convergence
("isolé","Isolated",None,"Isolado","Aislado","معزول","Pekee"),
("couverture partielle","Partial coverage",None,"Cobertura parcial","Cobertura parcial","تغطية جزئية","Ufunikaji wa sehemu"),
("couverture solide","Solid coverage",None,"Cobertura sólida","Cobertura sólida","تغطية قوية","Ufunikaji imara"),
("1 étude","1 study",None,"1 estudo","1 estudio","دراسة واحدة","Utafiti 1"),
# --- validation historique
("confirmee","Confirmed","Confirmée","Confirmada","Confirmada","مؤكد","Imethibitishwa"),
("partiellement confirmee","Partially confirmed","Partiellement confirmée","Parcialmente confirmada","Parcialmente confirmada","مؤكد جزئيًا","Imethibitishwa kwa sehemu"),
("infirmee","Refuted","Infirmée","Refutada","Refutada","مدحوض","Imekanushwa"),
# --- PRISMA
("Enregistrements identifiés (Europe PMC, PubMed, 2015 à aujourd'hui, sans préprints)","Records identified (Europe PMC, PubMed, 2015 to date, no preprints)",None,"Registos identificados (Europe PMC, PubMed, 2015 até hoje, sem preprints)","Registros identificados (Europe PMC, PubMed, 2015 hasta hoy, sin preprints)","السجلات المحددة (Europe PMC وPubMed، من 2015 حتى اليوم، دون طبعات أولية)","Rekodi zilizotambuliwa (Europe PMC, PubMed, 2015 hadi leo, bila machapisho ya awali)"),
("Doublons retirés","Duplicates removed",None,"Duplicados removidos","Duplicados eliminados","التكرارات المحذوفة","Marudio yaliyoondolewa"),
("Enregistrements examinés","Records screened",None,"Registos examinados","Registros examinados","السجلات المفحوصة","Rekodi zilizochunguzwa"),
("E2 retractée","E2 retracted",None,"E2 retratada","E2 retractada","E2 مسحوبة","E2 imeondolewa rasmi"),
("E7 revue ou revue systématique (à part, tier T1)","E7 review or systematic review (kept apart, tier T1)",None,"E7 revisão ou revisão sistemática (à parte, nível T1)","E7 revisión o revisión sistemática (aparte, nivel T1)","E7 مراجعة أو مراجعة منهجية (على حدة، المستوى T1)","E7 mapitio au mapitio ya kimfumo (kando, kiwango T1)"),
("E6 commentaire, éditorial, lettre, actualité","E6 commentary, editorial, letter, news",None,"E6 comentário, editorial, carta, notícia","E6 comentario, editorial, carta, noticia","E6 تعليق أو افتتاحية أو رسالة أو خبر","E6 maoni, tahariri, barua, habari"),
("E9 résumé absent ou inexploitable","E9 abstract missing or unusable",None,"E9 resumo ausente ou inutilizável","E9 resumen ausente o inutilizable","E9 الملخص غائب أو غير صالح","E9 muhtasari haupo au haufai"),
("E4 sans cadre africain","E4 no African setting",None,"E4 sem contexto africano","E4 sin contexto africano","E4 بلا سياق أفريقي","E4 hakuna muktadha wa Afrika"),
("E3 maladie non infectieuse","E3 non-infectious disease",None,"E3 doença não infeciosa","E3 enfermedad no infecciosa","E3 مرض غير معدٍ","E3 ugonjwa usioambukiza"),
("E5 pas de modèle prédictif détecté","E5 no predictive model detected",None,"E5 nenhum modelo preditivo detetado","E5 ningún modelo predictivo detectado","E5 لم يُكتشف نموذج تنبؤي","E5 hakuna modeli ya utabiri iliyogunduliwa"),
("Domaine ou modèle à confirmer par un humain (file de revue)","Domain or model to be confirmed by a human (review queue)",None,"Domínio ou modelo a confirmar por um humano (fila de revisão)","Ámbito o modelo por confirmar por una persona (cola de revisión)","مجال أو نموذج يحتاج تأكيدًا بشريًا (قائمة المراجعة)","Eneo au modeli ya kuthibitishwa na binadamu (foleni ya mapitio)"),
("Études incluses (règles, non validé humain)","Studies included (rules, not human-validated)",None,"Estudos incluídos (regras, sem validação humana)","Estudios incluidos (reglas, sin validación humana)","الدراسات المشمولة (قواعد، دون تحقق بشري)","Tafiti zilizojumuishwa (kanuni, bila uthibitisho wa binadamu)"),
# --- interface / alertes
("All","All","Tous","Todos","Todos","الكل","Zote"),
("Studies","Studies","Études","Estudos","Estudios","دراسات","Tafiti"),
("Studies with an author affiliated here: ","Studies with an author affiliated here: ","Études avec un auteur affilié ici : ","Estudos com um autor afiliado aqui: ","Estudios con un autor afiliado aquí: ","دراسات لها مؤلف منتسب هنا: ","Tafiti zenye mwandishi anayehusishwa hapa: "),
("RCC","RCC","CCR","CCR","CCR","RCC","RCC"),
("Unspecified","Unspecified","Non précisé","Não especificado","No especificado","غير محدد","Haijabainishwa"),
("Northern","Northern","Nord","Norte","Norte","الشمال","Kaskazini"),
("Western","Western","Ouest","Oeste","Occidente","الغرب","Magharibi"),
("Central","Central","Centre","Centro","Centro","الوسط","Kati"),
("Eastern","Eastern","Est","Leste","Este","الشرق","Mashariki"),
("Southern","Southern","Sud","Sul","Sur","الجنوب","Kusini"),
("high","High priority","Priorité haute","Prioridade alta","Prioridad alta","أولوية عالية","Kipaumbele cha juu"),
("medium","Medium priority","Priorité moyenne","Prioridade média","Prioridad media","أولوية متوسطة","Kipaumbele cha kati"),
("low","Low priority","Priorité basse","Prioridade baixa","Prioridad baja","أولوية منخفضة","Kipaumbele cha chini"),
("immediate","Immediate","Immédiat","Imediato","Inmediato","فوري","Mara moja"),
("weekly","Weekly","Hebdomadaire","Semanal","Semanal","أسبوعي","Kila wiki"),
("monthly","Monthly","Mensuel","Mensal","Mensual","شهري","Kila mwezi"),
("africa_cdc","Africa CDC","Africa CDC","Africa CDC","Africa CDC","مراكز أفريقيا لمكافحة الأمراض","Africa CDC"),
("moh","Ministries of Health","Ministères de la santé","Ministérios da Saúde","Ministerios de Salud","وزارات الصحة","Wizara za Afya"),
("rcc","Regional Collaborating Centres (RCC)","Centres de collaboration régionaux (CCR)","Centros de Colaboração Regionais (CCR)","Centros de Colaboración Regionales (CCR)","مراكز التعاون الإقليمية (RCC)","Vituo vya Ushirikiano vya Kanda (RCC)"),
("partner","Partners","Partenaires","Parceiros","Socios","الشركاء","Washirika"),
("analyst","Analysts","Analystes","Analistas","Analistas","المحللون","Wachambuzi"),
]: add(*r)
# --- termes de signal_detail (remplacement de sous-chaines ; ordre = plus long d'abord ; "preuve" garde le suffixe T3/T4)
S = [
("aucun critère de transparence","no transparency criterion","nenhum critério de transparência","ningún criterio de transparencia","لا معيار شفافية","hakuna kigezo cha uwazi"),
("épidémie active/surveillée","active/monitored outbreak","surto ativo/vigiado","brote activo/vigilado","فاشية نشطة/مرصودة","mlipuko unaoendelea/unaofuatiliwa"),
("dirigé depuis l'Afrique","led from Africa","liderado a partir de África","liderado desde África","بقيادة أفريقية","unaoongozwa kutoka Afrika"),
("mondial incl. Afrique","global incl. Africa","mundial incl. África","mundial incl. África","عالمي بما فيه أفريقيا","ulimwengu pamoja na Afrika"),
("pathogène prioritaire","priority pathogen","agente patogénico prioritário","patógeno prioritario","مسبب مرضي ذو أولوية","kimelea cha kipaumbele"),
("sortie prédictive","predictive output","resultado preditivo","resultado predictivo","مخرجات تنبؤية","matokeo ya utabiri"),
("centré Afrique","Africa-centred","centrado em África","centrado en África","محوره أفريقيا","unaolenga Afrika"),
("horizon proche","near horizon","horizonte próximo","horizonte cercano","أفق قريب","upeo wa karibu"),
("preuve","evidence","evidência","evidencia","أدلة","ushahidi"),
("≤90 j","≤90 d","≤90 d","≤90 d","≤90 يومًا","≤siku 90"),
("≤30 j","≤30 d","≤30 d","≤30 d","≤30 يومًا","≤siku 30"),
]
def rs(s):
    out = []
    for ch in s:
        o = ord(ch)
        if ch == '"': out.append('\\"')
        elif ch == '\\': out.append('\\\\')
        elif o > 126: out.append('\\u%04x' % o)
        else: out.append(ch)
    return '"' + ''.join(out) + '"'
keys = [d[0] for d in D]; assert len(keys) == len(set(keys)), [k for k in keys if keys.count(k) > 1]
lines = ["## >>> LABELS (genere par make_labels.py : ne pas editer a la main ; traductions provisoires a relire par des locuteurs natifs)", "LANGS <- c(\"en\", \"fr\", \"pt\", \"es\", \"ar\", \"sw\")", "TRX <- list("]
for i, lg in enumerate(L):
    ent = []
    for d in D:
        v = d[1 + i]
        if lg == "fr" and v is None: v = d[0]
        ent.append("%s = %s" % (rs(d[0]), rs(v)))
    lines.append("  %s = c(%s)%s" % (lg, ",\n    ".join(ent), "," if i < len(L) - 1 else ""))
lines.append(")")
lines.append("SIGT <- list(")
for i, lg in enumerate(L):
    if lg == "fr": lines.append("  fr = NULL,"); continue
    ent = ["%s = %s" % (rs(s[0]), rs(s[1 + (i if i < 1 else i - 1)])) for s in S]
    lines.append("  %s = c(%s)%s" % (lg, ", ".join(ent), "," if lg != "sw" else ""))
lines.append(")")
lines.append("## <<< LABELS")
block = "\n".join(lines) + "\n"
if __name__ == "__main__":
    p = "app.R"; t = open(p, encoding="utf-8").read()
    if "## >>> LABELS" in t:
        t = re.sub(r"## >>> LABELS.*?## <<< LABELS\n", lambda m: block, t, flags=re.S)
    else:
        anchor = 'cho <- function(x) c("All", sort(unique(x[nzchar(x) & !is.na(x)])))\n'
        assert anchor in t; t = t.replace(anchor, anchor + block)
    open(p, "w", encoding="utf-8", newline="\n").write(t); print("labels ok", len(D))
