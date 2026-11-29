/* PREIS-Modeling - voice guided tour (Web Speech API, no audio file, no external service).
   Language follows the dashboard language buttons. Numbers on the overview are read live from the page. */
(function(){
var TABS=['ov','inv','map','pred','conv','afr','mod','alr','prot','bt','dl','lim'];
var VOICE={en:'en-GB',fr:'fr-FR',pt:'pt-PT',es:'es-ES',ar:'ar-SA',sw:'sw-KE'};
var UI={
en:{voice:'Voice',btn:'Audio demo',play:'Play',pause:'Pause',stop:'Stop',next:'Next',prev:'Back',close:'Close',nov:'No English voice on this device: reading is silent (captions only). Use Microsoft Edge (natural voices) or add the voice in Windows Settings, Time and language, Speech.',unsup:'Audio is not supported by this browser.'},
fr:{voice:'Voix',btn:'Démo audio',play:'Lire',pause:'Pause',stop:'Arrêter',next:'Suivant',prev:'Retour',close:'Fermer',nov:'Aucune voix française sur cet appareil : lecture muette (sous-titres seulement). Utilisez Microsoft Edge (voix naturelles) ou ajoutez la voix dans Windows, Paramètres, Heure et langue, Voix.',unsup:'Ce navigateur ne gère pas l’audio.'},
pt:{voice:'Voz',btn:'Demo áudio',play:'Ouvir',pause:'Pausa',stop:'Parar',next:'Seguinte',prev:'Voltar',close:'Fechar',nov:'Sem voz portuguesa neste dispositivo: leitura muda (só legendas). Use o Microsoft Edge (vozes naturais) ou adicione a voz em Definições do Windows, Hora e idioma, Voz.',unsup:'Este navegador não suporta áudio.'},
es:{voice:'Voz',btn:'Demo de audio',play:'Escuchar',pause:'Pausa',stop:'Detener',next:'Siguiente',prev:'Atrás',close:'Cerrar',nov:'No hay voz en español en este dispositivo: lectura muda (solo subtítulos). Use Microsoft Edge (voces naturales) o añada la voz en Configuración de Windows, Hora e idioma, Voz.',unsup:'Este navegador no admite audio.'},
ar:{voice:'الصوت',btn:'عرض صوتي',play:'تشغيل',pause:'إيقاف مؤقت',stop:'إيقاف',next:'التالي',prev:'السابق',close:'إغلاق',nov:'لا يوجد صوت عربي على هذا الجهاز: القراءة صامتة (النص المكتوب فقط). استخدم Microsoft Edge (أصوات طبيعية) أو أضف الصوت من إعدادات Windows، الوقت واللغة، الكلام.',unsup:'هذا المتصفح لا يدعم الصوت.'},
sw:{voice:'Sauti',btn:'Onyesho la sauti',play:'Cheza',pause:'Simamisha',stop:'Komesha',next:'Endelea',prev:'Rudi',close:'Funga',nov:'Hakuna sauti ya Kiswahili kwenye kifaa hiki: usomaji ni kimya (maandishi tu). Tumia Microsoft Edge (sauti za asili) au ongeza sauti kwenye Mipangilio ya Windows, Saa na lugha, Hotuba.',unsup:'Kivinjari hiki hakitumii sauti.'}};
var S={
en:['Welcome to PREIS-Modeling, the Pan-African Real-time Epidemiological Intelligence System register of predictive modelling studies in Africa. The overview shows {a} retained studies, {b} with evidence level T3 or higher, covering {c} countries and {d} diseases. This is a research prototype, not yet validated by humans.',
'The Inventory lists every retained study in a searchable table. Use the filters on the left to narrow by year, disease, evidence level, region or country.',
'The Africa map shows the number of studies per country, with the totals by regional collaborating centre and the leading countries.',
'Predictions and evidence shows how strong the evidence is for each study, from tier T0 to T4. Evidence is read from abstracts only, so it is provisional.',
'Convergence shows study coverage by disease and country. Comparing independent groups and diverging values will be possible once authors and predicted values are extracted.',
'Africa focus shows the geographic scope of the studies and who leads the modelling, based on the affiliations of first and last authors.',
'The Modellers tab maps the countries of the authors’ affiliations. No individual researcher is named.',
'Alerts by audience shows which alerts would go to each audience, with a preview of the email. No real alert is sent before human validation.',
'The search protocol follows the PRISMA flow, recomputed at each run, together with the eligibility criteria.',
'Historical validation compares observed and predicted values for Ebola in West Africa in 2014 and 2015. A ratio of one means an exact prediction; below one is an overestimate.',
'Downloads lets you export the data behind the dashboard.',
'Methods and limits explains how the register is built and what it cannot yet tell you. Please read it before using the results. This is the end of the demo.'],
fr:['Bienvenue dans PREIS-Modeling, le registre des études de modélisation prédictive en Afrique du système PREIS, Pan-African Real-time Epidemiological Intelligence System. La vue d’ensemble montre {a} études retenues, dont {b} avec un niveau de preuve T3 ou plus, couvrant {c} pays et {d} maladies. Il s’agit d’un prototype de recherche, pas encore validé par des humains.',
'L’inventaire liste chaque étude retenue dans un tableau consultable. Utilisez les filtres à gauche pour affiner par année, maladie, niveau de preuve, région ou pays.',
'La carte de l’Afrique montre le nombre d’études par pays, avec les totaux par centre régional de collaboration et les principaux pays.',
'Prédictions et preuves montre la solidité de la preuve pour chaque étude, du niveau T0 à T4. La preuve est lue à partir des résumés seulement, elle est donc provisoire.',
'La convergence montre la couverture des études par maladie et par pays. Comparer des groupes indépendants et des valeurs divergentes sera possible quand les auteurs et les valeurs prédites seront extraits.',
'Le focus Afrique montre la portée géographique des études et qui dirige la modélisation, d’après les affiliations du premier et du dernier auteur.',
'L’onglet Modélisateurs cartographie les pays d’affiliation des auteurs. Aucun chercheur n’est nommé.',
'Alertes par public montre les alertes que recevrait chaque public, avec un aperçu du courriel. Aucune alerte réelle n’est envoyée avant la validation humaine.',
'Le protocole de recherche suit le diagramme PRISMA, recalculé à chaque exécution, avec les critères d’éligibilité.',
'La validation historique compare les valeurs observées et prédites pour Ebola en Afrique de l’Ouest en 2014 et 2015. Un rapport de un signifie une prédiction exacte ; en dessous de un, c’est une surestimation.',
'Téléchargements permet d’exporter les données du tableau de bord.',
'Méthodes et limites explique comment le registre est construit et ce qu’il ne peut pas encore dire. Merci de le lire avant d’utiliser les résultats. Fin de la démo.'],
pt:['Bem-vindo ao PREIS-Modeling, o registo de estudos de modelação preditiva em África do sistema PREIS, Pan-African Real-time Epidemiological Intelligence System. A visão geral mostra {a} estudos retidos, {b} com nível de evidência T3 ou superior, abrangendo {c} países e {d} doenças. Este é um protótipo de investigação, ainda não validado por humanos.',
'O inventário lista cada estudo retido numa tabela pesquisável. Use os filtros à esquerda para filtrar por ano, doença, nível de evidência, região ou país.',
'O mapa de África mostra o número de estudos por país, com os totais por centro regional de colaboração e os principais países.',
'Previsões e evidência mostra a solidez da evidência de cada estudo, do nível T0 ao T4. A evidência é lida apenas nos resumos, por isso é provisória.',
'A convergência mostra a cobertura dos estudos por doença e país. Comparar grupos independentes e valores divergentes será possível quando os autores e os valores previstos forem extraídos.',
'O foco em África mostra o âmbito geográfico dos estudos e quem lidera a modelação, com base nas afiliações do primeiro e do último autor.',
'O separador Modeladores mapeia os países de afiliação dos autores. Nenhum investigador é nomeado.',
'Alertas por público mostra os alertas que cada público receberia, com uma pré-visualização do e-mail. Nenhum alerta real é enviado antes da validação humana.',
'O protocolo de pesquisa segue o fluxo PRISMA, recalculado em cada execução, com os critérios de elegibilidade.',
'A validação histórica compara valores observados e previstos para o Ébola na África Ocidental em 2014 e 2015. Uma razão de um significa previsão exata; abaixo de um é uma sobrestimação.',
'Descarregamentos permite exportar os dados do painel.',
'Métodos e limites explica como o registo é construído e o que ainda não consegue dizer. Leia antes de usar os resultados. Fim da demonstração.'],
es:['Bienvenido a PREIS-Modeling, el registro de estudios de modelización predictiva en África del sistema PREIS, Pan-African Real-time Epidemiological Intelligence System. La vista general muestra {a} estudios retenidos, {b} con nivel de evidencia T3 o superior, que cubren {c} países y {d} enfermedades. Es un prototipo de investigación, aún no validado por humanos.',
'El inventario enumera cada estudio retenido en una tabla con búsqueda. Use los filtros de la izquierda para acotar por año, enfermedad, nivel de evidencia, región o país.',
'El mapa de África muestra el número de estudios por país, con los totales por centro regional de colaboración y los países principales.',
'Predicciones y evidencia muestra la solidez de la evidencia de cada estudio, del nivel T0 al T4. La evidencia se lee solo en los resúmenes, por lo que es provisional.',
'La convergencia muestra la cobertura de los estudios por enfermedad y país. Comparar grupos independientes y valores divergentes será posible cuando se extraigan los autores y los valores previstos.',
'El enfoque África muestra el alcance geográfico de los estudios y quién lidera la modelización, según las afiliaciones del primer y del último autor.',
'La pestaña Modeladores mapea los países de afiliación de los autores. No se nombra a ningún investigador.',
'Alertas por público muestra las alertas que recibiría cada público, con una vista previa del correo. No se envía ninguna alerta real antes de la validación humana.',
'El protocolo de búsqueda sigue el diagrama PRISMA, recalculado en cada ejecución, junto con los criterios de elegibilidad.',
'La validación histórica compara valores observados y previstos para el ébola en África Occidental en 2014 y 2015. Una razón de uno significa predicción exacta; por debajo de uno es una sobrestimación.',
'Descargas permite exportar los datos del panel.',
'Métodos y límites explica cómo se construye el registro y qué aún no puede decir. Léalo antes de usar los resultados. Fin de la demostración.'],
ar:['مرحبًا بكم في PREIS-Modeling، سجل دراسات النمذجة التنبؤية في أفريقيا ضمن نظام PREIS، النظام الأفريقي للمعلومات الوبائية في الوقت الحقيقي. تعرض النظرة العامة {a} دراسة معتمدة، منها {b} بمستوى أدلة T3 أو أعلى، وتغطي {c} بلدًا و{d} مرضًا. هذا نموذج بحثي أولي لم يتم التحقق منه بشريًا بعد.',
'يسرد الجرد كل دراسة معتمدة في جدول قابل للبحث. استخدم المرشحات على اليسار للتصفية حسب السنة أو المرض أو مستوى الأدلة أو الإقليم أو البلد.',
'تعرض خريطة أفريقيا عدد الدراسات في كل بلد، مع الإجماليات حسب مركز التعاون الإقليمي وأبرز البلدان.',
'تعرض التنبؤات والأدلة مدى قوة الأدلة لكل دراسة، من المستوى T0 إلى T4. تُقرأ الأدلة من الملخصات فقط، لذلك فهي مؤقتة.',
'يعرض التقارب تغطية الدراسات حسب المرض والبلد. ستصبح مقارنة المجموعات المستقلة والقيم المتباينة ممكنة عند استخراج المؤلفين والقيم المتوقعة.',
'يعرض التركيز على أفريقيا النطاق الجغرافي للدراسات ومن يقود النمذجة، استنادًا إلى انتماءات المؤلف الأول والأخير.',
'تعرض علامة تبويب النمذجين بلدان انتماء المؤلفين على الخريطة. لا يُذكر أي باحث بالاسم.',
'تعرض التنبيهات حسب الجمهور التنبيهات التي سيتلقاها كل جمهور، مع معاينة للرسالة الإلكترونية. لا يُرسل أي تنبيه حقيقي قبل التحقق البشري.',
'يتبع بروتوكول البحث مخطط PRISMA، ويُعاد حسابه عند كل تشغيل، مع معايير الأهلية.',
'يقارن التحقق التاريخي بين القيم المرصودة والمتوقعة لإيبولا في غرب أفريقيا في عامي 2014 و2015. النسبة واحد تعني تنبؤًا دقيقًا، وما دون الواحد يعني مبالغة في التقدير.',
'يتيح قسم التنزيلات تصدير البيانات الخاصة بلوحة المتابعة.',
'تشرح المنهجية والحدود كيفية بناء السجل وما لا يستطيع قوله حتى الآن. يرجى قراءتها قبل استخدام النتائج. وهنا ينتهي العرض.'],
sw:['Karibu PREIS-Modeling, rejista ya tafiti za uundaji wa miundo ya kutabiri barani Afrika katika mfumo wa PREIS, Pan-African Real-time Epidemiological Intelligence System. Muhtasari unaonyesha tafiti {a} zilizochaguliwa, {b} zikiwa na kiwango cha ushahidi T3 au zaidi, zinazohusu nchi {c} na magonjwa {d}. Huu ni mfano wa utafiti, haujathibitishwa na binadamu bado.',
'Orodha inaonyesha kila utafiti uliochaguliwa kwenye jedwali linaloweza kutafutwa. Tumia vichujio vilivyo kushoto kuchagua kwa mwaka, ugonjwa, kiwango cha ushahidi, kanda au nchi.',
'Ramani ya Afrika inaonyesha idadi ya tafiti kwa kila nchi, pamoja na jumla kwa kila kituo cha kanda cha ushirikiano na nchi zinazoongoza.',
'Utabiri na ushahidi unaonyesha nguvu ya ushahidi wa kila utafiti, kuanzia kiwango T0 hadi T4. Ushahidi unasomwa kutoka kwenye vifupisho tu, kwa hiyo ni wa muda.',
'Muunganiko unaonyesha ufikiaji wa tafiti kwa ugonjwa na nchi. Kulinganisha makundi huru na thamani zinazotofautiana kutawezekana baada ya kutoa waandishi na thamani zilizotabiriwa.',
'Mwelekeo wa Afrika unaonyesha wigo wa kijiografia wa tafiti na nani anayeongoza uundaji wa miundo, kulingana na ushirika wa mwandishi wa kwanza na wa mwisho.',
'Kichupo cha Waundaji miundo kinaonyesha nchi za ushirika wa waandishi kwenye ramani. Hakuna mtafiti anayetajwa kwa jina.',
'Tahadhari kwa hadhira inaonyesha tahadhari ambazo kila hadhira ingepokea, pamoja na muhtasari wa barua pepe. Hakuna tahadhari halisi inayotumwa kabla ya uthibitisho wa binadamu.',
'Itifaki ya utafutaji inafuata mchoro wa PRISMA, unaokokotolewa upya kila mara, pamoja na vigezo vya kustahili.',
'Uthibitisho wa kihistoria unalinganisha thamani zilizoonekana na zilizotabiriwa kwa Ebola Afrika Magharibi mwaka 2014 na 2015. Uwiano wa moja unamaanisha utabiri sahihi; chini ya moja ni makadirio ya juu kupita kiasi.',
'Upakuaji hukuruhusu kuhamisha data ya dashibodi.',
'Mbinu na mipaka inaeleza jinsi rejista inavyojengwa na kile ambacho bado haiwezi kusema. Tafadhali isome kabla ya kutumia matokeo. Hapa ndipo onyesho linapoishia.']};
var FILT={
en:{intro:'Filters applied: ',none:'No filter is applied. ',years:'years {a} to {b}',lab:['disease','evidence level','region','country','geographic scope'],cand:'including candidates to review',sep:', ',match:'{n} studies match, {t} with evidence T3 or higher, covering {c} countries and {d} diseases.'},
fr:{intro:'Filtres appliqués : ',none:'Aucun filtre n’est appliqué. ',years:'années {a} à {b}',lab:['maladie','niveau de preuve','région','pays','portée géographique'],cand:'candidats à vérifier inclus',sep:', ',match:'{n} études correspondent, dont {t} avec une preuve T3 ou plus, couvrant {c} pays et {d} maladies.'},
pt:{intro:'Filtros aplicados: ',none:'Nenhum filtro aplicado. ',years:'anos {a} a {b}',lab:['doença','nível de evidência','região','país','âmbito geográfico'],cand:'incluindo candidatos a rever',sep:', ',match:'{n} estudos correspondem, {t} com evidência T3 ou superior, abrangendo {c} países e {d} doenças.'},
es:{intro:'Filtros aplicados: ',none:'No hay ningún filtro aplicado. ',years:'años {a} a {b}',lab:['enfermedad','nivel de evidencia','región','país','alcance geográfico'],cand:'incluidos candidatos por revisar',sep:', ',match:'{n} estudios coinciden, {t} con evidencia T3 o superior, que cubren {c} países y {d} enfermedades.'},
ar:{intro:'المرشحات المطبقة: ',none:'لا يوجد مرشح مطبق. ',years:'السنوات من {a} إلى {b}',lab:['المرض','مستوى الأدلة','الإقليم','البلد','النطاق الجغرافي'],cand:'مع المرشحين للمراجعة',sep:'، ',match:'{n} دراسة مطابقة، منها {t} بمستوى أدلة T3 أو أعلى، تغطي {c} بلدًا و{d} مرضًا.'},
sw:{intro:'Vichujio vilivyotumika: ',none:'Hakuna kichujio kilichotumika. ',years:'miaka {a} hadi {b}',lab:['ugonjwa','kiwango cha ushahidi','kanda','nchi','wigo wa kijiografia'],cand:'pamoja na wagombea wa kupitiwa',sep:', ',match:'Tafiti {n} zinalingana, {t} zikiwa na ushahidi T3 au zaidi, zinazohusu nchi {c} na magonjwa {d}.'}};
var FIDS=['f_path','f_tier','f_rcc','f_ctry','f_scope'],FALL=['f_year','f_path','f_tier','f_rcc','f_ctry','f_scope','f_cand'];
var cur=0,playing=false,paused=false,sess=0,box,cap,bar,btn,ft,warn,vsel;
function lang(){var c=document.querySelector('input[name=ui_lang]:checked');return (c&&S[c.value])?c.value:'en';}
function iv(id){try{return window.Shiny.shinyapp.$inputValues[id];}catch(e){return undefined;}}
function nums(){var o=null;try{var v=window.Shiny.shinyapp.$values.at_stats;if(v){var p=String(v).split('|');if(p.length>=4)o={n:p[0],t:p[1],c:p[2],d:p[3]};}}catch(e){}
  if(!o){var h=document.querySelectorAll('.small-box h3'),g=function(i){return h[i]?h[i].textContent.trim():'?';};o={n:g(0),t:g(1),c:g(2),d:g(3)};}
  o.a=o.n;o.b=o.t;return o;}
function fill(t,n){return t.replace(/\{(\w)\}/g,function(m,k){return n[k]==null?'?':n[k];});}
function text(i){return fill(S[lang()][i],nums());}
function selText(id){var v=iv(id);if(v==null||v==='All'||v==='')return null;var el=document.querySelector('#'+id+' ~ .selectize-control .item');return (el&&el.textContent.trim())||String(v);}
function activeFilters(){var F=FILT[lang()],out=[];
  try{var sl=window.jQuery('#f_year').data('ionRangeSlider'),y=iv('f_year');if(sl&&y&&y.length===2&&(y[0]!==sl.options.min||y[1]!==sl.options.max))out.push(fill(F.years,{a:y[0],b:y[1]}));}catch(e){}
  FIDS.forEach(function(id,k){var t=selText(id);if(t)out.push(F.lab[k]+' '+t);});
  if(iv('f_cand')===true)out.push(F.cand);
  return out;}
function leadSentence(force){var F=FILT[lang()],a=activeFilters();if(!a.length&&!force)return '';
  return (a.length?F.intro+a.join(F.sep)+'. ':F.none)+fill(F.match,nums());}
var PREF={en:['en-NG','en-KE','en-ZA','en-TZ','en-GH','en-GB','en-US'],fr:['fr-CD','fr-CM','fr-SN','fr-CI','fr-FR','fr-CA','fr-BE','fr-CH'],pt:['pt-AO','pt-MZ','pt-PT','pt-BR'],es:['es-GQ','es-ES','es-MX','es-US'],ar:['ar-DZ','ar-MA','ar-TN','ar-LY','ar-EG','ar-SA'],sw:['sw-KE','sw-TZ']};
/* rate, pause after a sentence / a comma / a step (ms): slower and longer pauses where voices are scarcer or the language needs more room */
var PACE={en:{r:0.95,s:480,c:200,t:800},fr:{r:0.95,s:520,c:220,t:850},pt:{r:0.93,s:540,c:230,t:900},es:{r:0.95,s:500,c:210,t:850},ar:{r:0.88,s:700,c:320,t:1100},sw:{r:0.9,s:640,c:280,t:1000}};
var chosen={};try{chosen=JSON.parse(localStorage.getItem('at_voice')||'{}')||{};}catch(e){}
function voicesFor(l){var vs=(window.speechSynthesis.getVoices()||[]).filter(function(v){return v.lang&&v.lang.toLowerCase().slice(0,2)===l;}),P=PREF[l]||[];
  function sc(v){var k=P.map(function(x){return x.toLowerCase();}).indexOf(v.lang.toLowerCase().replace('_','-'));if(k<0)k=50;return k*10-(/natural|neural|online/i.test(v.name)?5:0);}
  return vs.sort(function(a,b){return sc(a)-sc(b);});}
function voice(l){var vs=voicesFor(l);if(chosen[l]){var c=vs.filter(function(v){return v.voiceURI===chosen[l];})[0];if(c)return c;}return vs[0]||null;}
function goTab(i){var a=document.querySelector('.sidebar-menu a[data-value="'+TABS[i]+'"]');if(a)a.click();}
function reserve(){var cw=document.querySelector('.content-wrapper');if(cw)cw.style.paddingBottom=(box&&!box.hidden)?(box.offsetHeight+6)+'px':'';}
function setCap(i,lead){var l=lang();cap.textContent=((lead?lead+' ':'')+((lead&&i===0)?'':text(i))).trim();cap.dir=(l==='ar')?'rtl':'ltr';bar.textContent=(i+1)+' / '+TABS.length;reserve();}
function labels(){var u=UI[lang()];fillVoices();btn.querySelector('.at-lbl').textContent=u.btn;btn.title=u.btn;btn.setAttribute('aria-label',u.btn);box.querySelector('.at-play').textContent=(playing&&!paused)?u.pause:u.play;box.querySelector('.at-stop').textContent=u.stop;box.querySelector('.at-next').textContent=u.next;box.querySelector('.at-prev').textContent=u.prev;box.querySelector('.at-close').setAttribute('aria-label',u.close);}
function chunks(t,l){var P=PACE[l],out=[],sents=t.match(/[^.!?؟]+[.!?؟]?/g)||[t];
  sents.forEach(function(x){x=x.trim();if(!x)return;var cs=(x.length>110)?(x.match(/[^,،;؛:]+[,،;؛:]?/g)||[x]):[x];cs.forEach(function(c,k){c=c.trim();if(c)out.push({t:c,p:(k===cs.length-1)?P.s:P.c});});});return out;}
function say(i,my,lead){
  if(my!==sess)return;
  if(i>=TABS.length){stopAll(false);return;}
  cur=i;goTab(i);setCap(i,lead);
  var l=lang(),P=PACE[l],t=((lead?lead+' ':'')+((lead&&i===0)?'':text(i))).trim(),parts=chunks(t,l),k=0,v=voice(l),u=UI[l];
  warn.hidden=!!v;warn.textContent=v?'':'⚠ '+u.nov;fillVoices();
  function nextPart(){
    if(my!==sess||!playing)return;
    if(!v&&paused){setTimeout(nextPart,300);return;}
    if(k>=parts.length){setTimeout(function(){say(i+1,my,'');},P.t);return;}
    var seg=parts[k++];
    if(!v){setTimeout(nextPart,Math.max(900,seg.t.length*65)+seg.p);return;}
    var ut=new SpeechSynthesisUtterance(seg.t);ut.lang=v.lang;ut.voice=v;ut.rate=P.r;ut.pitch=0.97;
    ut.onend=function(){setTimeout(nextPart,seg.p);};ut.onerror=function(){if(my===sess&&playing)setTimeout(nextPart,seg.p);};
    window.speechSynthesis.speak(ut);
  }
  nextPart();
}
function fillVoices(){if(!vsel)return;var l=lang(),vs=voicesFor(l),cv=voice(l);vsel.innerHTML='';vsel.hidden=!vs.length;vs.forEach(function(v){var o=document.createElement('option');o.value=v.voiceURI;o.textContent=v.name.replace(/^Microsoft\s+/,'').replace(/\s+-\s+.*/,'')+' ('+v.lang+')';if(cv&&v.voiceURI===cv.voiceURI)o.selected=true;vsel.appendChild(o);});vsel.title=UI[l].voice;}
function startAt(i,useLead,force){window.speechSynthesis.cancel();sess++;playing=true;paused=false;box.hidden=false;document.body.classList.add('at-open');labels();say(i,sess,useLead?leadSentence(force):'');}
function stopAll(close){window.speechSynthesis.cancel();sess++;playing=false;paused=false;labels();if(close){box.hidden=true;document.body.classList.remove('at-open');reserve();}}
function waitIdle(cb){var done=false;function f(){if(done)return;done=true;setTimeout(cb,250);}try{window.jQuery(document).one('shiny:idle',f);}catch(e){}setTimeout(f,2500);}
function build(){
  if(!('speechSynthesis' in window)||!document.body||document.getElementById('at-btn'))return;
  var st=document.createElement('style');st.textContent='#at-btn{position:absolute;right:12px;top:15px;z-index:1100;background:#F0B323;color:#0F2E1B;border:0;border-radius:18px;padding:6px 14px;font-weight:800;font-size:13px;cursor:pointer;white-space:nowrap}#at-btn:hover{background:#ffc83d}@media(max-width:1200px){#at-btn .at-lbl{display:none}#at-btn{padding:6px 10px}}#at-box{position:fixed;left:230px;right:0;bottom:0;z-index:1040;background:#fff;border-top:3px solid #1A5632;box-shadow:0 -3px 10px rgba(0,0,0,.18);display:flex;align-items:center;gap:12px;padding:6px 14px;font-size:13px;color:#222}body.sidebar-collapse #at-box{left:0}@media(max-width:767px){#at-box{left:0;flex-wrap:wrap}}#at-box[hidden]{display:none}#at-box .at-step{flex:none;background:#1A5632;color:#fff;border-radius:10px;padding:2px 9px;font-weight:700;font-size:12px}#at-box .at-main{flex:1 1 auto;min-width:0}#at-cap{max-height:4.4em;overflow:auto;line-height:1.4}#at-box .at-warn{margin-top:3px;font-size:11.5px;font-weight:700;color:#8a4b00;background:#FFF3CD;border-radius:4px;padding:2px 6px}#at-box .at-voice{max-width:170px;font-size:11.5px;border:1px solid #1A5632;border-radius:10px;padding:1px 4px;background:#fff;color:#1A5632}#at-box .at-ctl{flex:none;display:flex;gap:5px;flex-wrap:wrap}#at-box .at-ctl button{background:#1A5632;color:#fff;border:0;border-radius:14px;padding:3px 11px;font-size:12px;cursor:pointer}#at-box .at-ctl button:hover{background:#14442A}#at-box .at-ctl .at-close{background:#8a1c1c;font-size:15px;line-height:1;padding:2px 9px}';
  document.head.appendChild(st);
  var nav=document.querySelector('.main-header .navbar')||document.body;
  btn=document.createElement('button');btn.id='at-btn';btn.type='button';btn.className='no-tr';btn.innerHTML='🔊 <span class="at-lbl"></span>';nav.appendChild(btn);
  box=document.createElement('div');box.id='at-box';box.hidden=true;box.className='no-tr';
  box.innerHTML='<span class="at-step"></span><div class="at-main"><div id="at-cap" aria-live="polite"></div><div class="at-warn" hidden></div></div><div class="at-ctl"><select class="at-voice" hidden></select><button type="button" class="at-prev"></button><button type="button" class="at-play"></button><button type="button" class="at-stop"></button><button type="button" class="at-next"></button><button type="button" class="at-close">×</button></div>';
  document.body.appendChild(box);cap=box.querySelector('#at-cap');bar=box.querySelector('.at-step');warn=box.querySelector('.at-warn');vsel=box.querySelector('.at-voice');vsel.onchange=function(){chosen[lang()]=vsel.value;try{localStorage.setItem('at_voice',JSON.stringify(chosen));}catch(e){}if(playing)startAt(cur,false);};
  btn.onclick=function(){if(box.hidden){startAt(0,false);}else{stopAll(true);}};
  box.querySelector('.at-close').onclick=function(){stopAll(true);};
  box.querySelector('.at-stop').onclick=function(){stopAll(false);};
  box.querySelector('.at-play').onclick=function(){
    if(!playing){startAt(cur,true);}
    else if(paused){paused=false;window.speechSynthesis.resume();labels();}
    else{paused=true;window.speechSynthesis.pause();labels();}};
  box.querySelector('.at-next').onclick=function(){startAt(Math.min(cur+1,TABS.length-1),true);};
  box.querySelector('.at-prev').onclick=function(){startAt(Math.max(cur-1,0),true);};
  /* language change: re-read the current step in the new language */
  document.addEventListener('change',function(e){if(e.target&&e.target.name==='ui_lang'){setTimeout(function(){if(!box.hidden){if(playing)startAt(cur,true);else setCap(cur,leadSentence(false));}labels();},300);}});
  /* manual tab click (real user click only): the audio goes and reads that tab, with the active filters */
  document.addEventListener('click',function(e){if(!e.isTrusted||box.hidden)return;var a=e.target.closest&&e.target.closest('.sidebar-menu a[data-value]');if(!a)return;var k=TABS.indexOf(a.getAttribute('data-value'));if(k<0)return;setTimeout(function(){if(playing)startAt(k,true);else{cur=k;setCap(k,leadSentence(false));}},150);},true);
  /* filter change: wait for the dashboard to recompute, then read the new filters and figures */
  try{window.jQuery(document).on('shiny:inputchanged',function(e){if(box.hidden||FALL.indexOf(e.name)<0)return;clearTimeout(ft);ft=setTimeout(function(){waitIdle(function(){if(playing)startAt(cur,true,true);else setCap(cur,leadSentence(true));});},700);});}catch(e){}
  if(window.ResizeObserver)new ResizeObserver(reserve).observe(box);try{window.speechSynthesis.addEventListener('voiceschanged',function(){fillVoices();});}catch(e){}
  window.addEventListener('beforeunload',function(){window.speechSynthesis.cancel();});
  setCap(0);labels();
}
var iv0=setInterval(function(){if(document.body&&document.querySelector('.sidebar-menu')&&window.jQuery){clearInterval(iv0);build();}},400);
})();
