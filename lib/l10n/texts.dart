import 'msg.dart';

/// Every fixed text in the app: Telugu, English, Hindi, Tamil.
///
/// UNVERIFIED: a Telugu, Hindi and Tamil speaker still has to read these.
abstract final class T {
  // General
  static const next = Msg('తర్వాత', 'Next', 'आगे', 'அடுத்து');
  static const back = Msg('వెనక్కి', 'Back', 'पीछे', 'பின்');
  static const close = Msg('మూసేయండి', 'Close', 'बंद करें', 'மூடு');
  static const yes = Msg('సరే', 'Yes', 'हाँ', 'சரி');
  static const no = Msg('కాదు', 'No', 'नहीं', 'இல்ல');
  static const change = Msg('మార్చండి', 'Change', 'बदलें', 'மாற்று');
  static const save = Msg('సేవ్ చేయండి', 'Save', 'सेव करें', 'சேமி');
  static const skip = Msg('వద్దు, తర్వాత', 'Skip', 'अभी नहीं', 'பிறகு');
  static const home = Msg('ఇంటికి', 'Home', 'होम', 'முகப்பு');
  static const inches = Msg('ఇంచులు', 'inches', 'इंच', 'இன்ச்');
  static const loadFailed = Msg(
    'యాప్ తెరవడంలో సమస్య వచ్చింది. మీ సమాచారం అలాగే ఉంది.',
    'The app could not open its data. Nothing was deleted.',
    'ऐप खुलने में दिक्कत आई। आपकी जानकारी सुरक्षित है।',
    'ஆப் திறப்பதில் சிக்கல். உங்கள் தகவல் அப்படியே உள்ளது.',
  );
  static const tryAgain = Msg(
    'మళ్ళీ ప్రయత్నించండి',
    'Try again',
    'फिर कोशिश करें',
    'மீண்டும் முயற்சி',
  );

  // Mic
  static const micSpeak = Msg(
    'నొక్కి చెప్పండి',
    'Tap and speak',
    'दबाकर बोलिए',
    'தட்டிப் பேசுங்கள்',
  );
  static const micListening = Msg(
    'వింటున్నాను…',
    'Listening…',
    'सुन रहा हूँ…',
    'கேட்கிறேன்…',
  );
  static const micSpeaking = Msg(
    'చెప్తున్నాను…',
    'Speaking…',
    'बोल रहा हूँ…',
    'பேசுகிறேன்…',
  );
  static const micOff = Msg(
    'వాయిస్ లేదు, చేత్తో ఎంచుకోండి',
    'No voice, use touch',
    'आवाज़ नहीं है, हाथ से चुनें',
    'குரல் இல்லை, கையால் தேர்வு செய்யுங்கள்',
  );

  // Home
  static const newOrder = Msg(
    'కొత్త ఆర్డర్',
    'New order',
    'नया ऑर्डर',
    'புதிய ஆர்டர்',
  );
  static const unfinished = Msg(
    'సగంలో ఉన్న ఆర్డర్',
    'Unfinished order',
    'अधूरा ऑर्डर',
    'பாதியில் உள்ள ஆர்டர்',
  );
  static const resume = Msg(
    'కొనసాగించండి',
    'Continue',
    'जारी रखें',
    'தொடரவும்',
  );
  static const discard = Msg('తీసేయండి', 'Discard', 'हटाएँ', 'நீக்கு');
  static const discardQuestion = Msg(
    'ఈ సగం ఆర్డర్ తీసేయాలా?',
    'Discard this unfinished order?',
    'यह अधूरा ऑर्डर हटाएँ?',
    'இந்தப் பாதி ஆர்டரை நீக்கவா?',
  );
  static const keep = Msg('ఉంచండి', 'Keep', 'रहने दें', 'இருக்கட்டும்');
  static const savedOrders = Msg(
    'సేవ్ చేసిన ఆర్డర్లు',
    'Saved orders',
    'सेव किए ऑर्डर',
    'சேமித்த ஆர்டர்கள்',
  );
  static const noOrders = Msg(
    'ఇంకా ఆర్డర్లు లేవు',
    'No orders yet',
    'अभी कोई ऑर्डर नहीं',
    'இன்னும் ஆர்டர் இல்லை',
  );
  static const settings = Msg(
    'సెట్టింగ్స్',
    'Settings',
    'सेटिंग्स',
    'அமைப்புகள்',
  );
  static const voiceNeedsHelp = Msg(
    'వాయిస్ సిద్ధంగా లేదు. ఇక్కడ నొక్కండి.',
    'Voice is not ready. Tap here.',
    'आवाज़ तैयार नहीं है। यहाँ दबाएँ।',
    'குரல் தயாராக இல்லை. இங்கே தட்டுங்கள்.',
  );
  static const delivery = Msg('డెలివరీ', 'Delivery', 'डिलीवरी', 'டெலிவரி');

  // Order flow
  static const askName = Msg(
    'కస్టమర్ పేరు చెప్పండి',
    "Say the customer's name",
    'ग्राहक का नाम बोलिए',
    'வாடிக்கையாளர் பெயர் சொல்லுங்கள்',
  );
  static const sayAllAtOnce = Msg(
    'పేరు, కొలతలు, తేదీ అన్నీ ఒకేసారి కూడా చెప్పవచ్చు',
    'You can also say the name, sizes and date all at once',
    'नाम, नाप, तारीख सब एक साथ भी बोल सकते हैं',
    'பெயர், அளவு, தேதி எல்லாம் ஒரே முறையும் சொல்லலாம்',
  );
  static const nameLabel = Msg('పేరు', 'Name', 'नाम', 'பெயர்');
  static const typeName = Msg(
    'ఇక్కడ పేరు రాయండి',
    'Type the name here',
    'यहाँ नाम लिखें',
    'இங்கே பெயர் எழுதுங்கள்',
  );
  static const nameNeeded = Msg(
    'పేరు కావాలి',
    'A name is needed',
    'नाम चाहिए',
    'பெயர் வேண்டும்',
  );
  static const oldOrNew = Msg(
    'ఈ పేరుతో కస్టమర్ ఉన్నారు. వీళ్ళేనా?',
    'This name is already here. Is it the same person?',
    'इस नाम का ग्राहक पहले से है। क्या यही हैं?',
    'இந்தப் பெயரில் ஒருவர் இருக்கிறார். இவர்தானா?',
  );
  static const newCustomer = Msg(
    'కొత్త కస్టమర్',
    'New customer',
    'नया ग्राहक',
    'புதிய வாடிக்கையாளர்',
  );
  static const noMobile = Msg(
    'ఫోన్ నంబర్ లేదు',
    'No mobile number',
    'फोन नंबर नहीं है',
    'போன் நம்பர் இல்லை',
  );
  static const lastOrder = Msg(
    'చివరి ఆర్డర్',
    'Last order',
    'पिछला ऑर्डर',
    'கடைசி ஆர்டர்',
  );
  static const askGarment = Msg(
    'ఏం కుట్టాలి? బ్లౌజా, పంజాబీ డ్రెస్సా?',
    'What to stitch? Blouse or Punjabi dress?',
    'क्या सिलना है? ब्लाउज़ या पंजाबी ड्रेस?',
    'என்ன தைக்க வேண்டும்? பிளவுஸா, பஞ்சாபி டிரஸ்ஸா?',
  );
  static const garmentLabel = Msg(
    'ఏం కుట్టాలి',
    'Garment',
    'क्या सिलना है',
    'என்ன தைக்க',
  );
  static const askMeasures = Msg(
    'కొలతలు చెప్పండి',
    'Say the measurements',
    'नाप बोलिए',
    'அளவுகள் சொல்லுங்கள்',
  );
  static const measuresLabel = Msg('కొలతలు', 'Measurements', 'नाप', 'அளவுகள்');
  static const tapToFill = Msg('నొక్కండి', 'Tap', 'दबाएँ', 'தட்டுங்கள்');
  static const notGiven = Msg(
    'కొలత లేదు',
    'Not given',
    'नाप नहीं है',
    'அளவு இல்லை',
  );
  static const noneLeft = Msg(
    'మిగతా కొలతలు లేవు',
    'No more measurements',
    'बाकी नाप नहीं हैं',
    'மற்ற அளவுகள் இல்லை',
  );
  static const seeAll = Msg(
    'అన్నీ చూడండి',
    'Check all',
    'सब देखें',
    'எல்லாம் பார்க்க',
  );
  static const askOk = Msg('సరేనా?', 'Is it correct?', 'ठीक है?', 'சரியா?');
  static const askWhatToChange = Msg(
    'ఏది మార్చాలి?',
    'What should change?',
    'क्या बदलना है?',
    'எதை மாற்ற வேண்டும்?',
  );
  static const readAgain = Msg(
    'మళ్ళీ చదవండి',
    'Read again',
    'फिर से पढ़ें',
    'மீண்டும் படி',
  );
  static const askDelivery = Msg(
    'డెలివరీ ఎప్పుడు ఇవ్వాలి?',
    'When is the delivery?',
    'डिलीवरी कब देनी है?',
    'டெலிவரி எப்போது தர வேண்டும்?',
  );
  static const whichDate = Msg(
    'ఏ తేదీ?',
    'Which date?',
    'कौन सी तारीख?',
    'எந்த தேதி?',
  );
  static const tomorrow = Msg('రేపు', 'Tomorrow', 'कल', 'நாளை');
  static const dayAfter = Msg('ఎల్లుండి', 'Day after', 'परसों', 'நாளை மறுநாள்');
  static const calendar = Msg('క్యాలెండర్', 'Calendar', 'कैलेंडर', 'காலண்டர்');
  static const otherDate = Msg(
    'వేరే తేదీ',
    'Another date',
    'दूसरी तारीख',
    'வேறு தேதி',
  );
  static const saved = Msg(
    'సేవ్ అయింది',
    'Saved',
    'सेव हो गया',
    'சேமித்தாச்சு',
  );
  static const askMore = Msg(
    'ఇంకా వివరాలు కలపాలా?',
    'Add more details?',
    'और जानकारी जोड़ें?',
    'மேலும் விவரம் சேர்க்கவா?',
  );
  static const addMore = Msg(
    'వివరాలు కలపండి',
    'Add details',
    'जानकारी जोड़ें',
    'விவரம் சேர்க்க',
  );
  static const enough = Msg('చాలు', 'Finish', 'बस, हो गया', 'போதும்');
  static const saveFailed = Msg(
    'సేవ్ కాలేదు. మళ్ళీ నొక్కండి.',
    'Not saved. Please try again.',
    'सेव नहीं हुआ। फिर दबाएँ।',
    'சேமிக்கவில்லை. மீண்டும் தட்டுங்கள்.',
  );

  static const savedAll = Msg(
    'సేవ్ అయింది. వివరాలన్నీ భద్రంగా ఉన్నాయి.',
    'Saved. All the details are safe.',
    'सेव हो गया। सारी जानकारी सुरक्षित है।',
    'சேமித்தாச்சு. எல்லா விவரமும் பத்திரம்.',
  );
  static const askConfirm = Msg(
    'కన్ఫర్మ్ చేయాలా?',
    'Shall I confirm?',
    'पक्का करूँ?',
    'உறுதி செய்யவா?',
  );
  static const sayChanges = Msg(
    'ఏమైనా మార్చాలంటే చెప్పండి.',
    'Say anything you want to change.',
    'कुछ बदलना हो तो बोलिए।',
    'ஏதாவது மாற்ற வேண்டுமென்றால் சொல்லுங்கள்.',
  );
  static const mobileMissed = Msg(
    'ఫోన్ నంబర్ సరిగ్గా వినిపించలేదు.',
    'The mobile number was not clear.',
    'फोन नंबर साफ़ सुनाई नहीं दिया।',
    'போன் நம்பர் தெளிவாகக் கேட்கவில்லை.',
  );
  static const dateMissed = Msg(
    'డెలివరీ తేదీ అర్థం కాలేదు.',
    'The delivery date was not clear.',
    'डिलीवरी की तारीख समझ नहीं आई।',
    'டெலிவரி தேதி புரியவில்லை.',
  );
  static const moneyMissed = Msg(
    'రూపాయలు ఎన్నో అర్థం కాలేదు.',
    'The amount was not clear.',
    'रकम समझ नहीं आई।',
    'எவ்வளவு ரூபாய் என்று புரியவில்லை.',
  );
  static const measuresMissed = Msg(
    'కొన్ని కొలతలు అర్థం కాలేదు.',
    'Some measurements were not clear.',
    'कुछ नाप समझ नहीं आए।',
    'சில அளவுகள் புரியவில்லை.',
  );
  static Msg dayFull(int n) => Msg(
    'ఆ రోజు ఇప్పటికే $n ఆర్డర్లు ఉన్నాయి',
    'That day already has $n orders',
    'उस दिन पहले से $n ऑर्डर हैं',
    'அந்த நாளில் ஏற்கனவே $n ஆர்டர்கள் உள்ளன',
  );

  // Extra details
  static const askMobile = Msg(
    'ఫోన్ నంబర్ చెప్పండి',
    'Say the mobile number',
    'फोन नंबर बोलिए',
    'போன் நம்பர் சொல்லுங்கள்',
  );
  static const mobileLabel = Msg(
    'ఫోన్ నంబర్',
    'Mobile number',
    'फोन नंबर',
    'போன் நம்பர்',
  );
  static const mobileUnclear = Msg(
    'పది అంకెల నంబర్ కావాలి. మళ్ళీ చెప్పండి.',
    'A 10-digit number is needed. Please say it again.',
    'दस अंकों का नंबर चाहिए। फिर बोलिए।',
    'பத்து இலக்க நம்பர் வேண்டும். மீண்டும் சொல்லுங்கள்.',
  );
  static const askDesign = Msg(
    'డిజైన్ గురించి చెప్పండి',
    'Describe the design',
    'डिज़ाइन के बारे में बोलिए',
    'டிசைன் பற்றி சொல்லுங்கள்',
  );
  static const designLabel = Msg('డిజైన్', 'Design', 'डिज़ाइन', 'டிசைன்');
  static const typeDesign = Msg(
    'ఇక్కడ రాయండి',
    'Type here',
    'यहाँ लिखें',
    'இங்கே எழுதுங்கள்',
  );
  static const askPrice = Msg(
    'మొత్తం ధర ఎంత?',
    'What is the total price?',
    'कुल दाम कितना है?',
    'மொத்த விலை எவ்வளவு?',
  );
  static const priceLabel = Msg('ధర', 'Price', 'दाम', 'விலை');
  static const askAdvance = Msg(
    'అడ్వాన్స్ ఎంత ఇచ్చారు?',
    'How much advance?',
    'एडवांस कितना दिया?',
    'அட்வான்ஸ் எவ்வளவு?',
  );
  static const advanceLabel = Msg(
    'అడ్వాన్స్',
    'Advance',
    'एडवांस',
    'அட்வான்ஸ்',
  );
  static const balanceLabel = Msg(
    'ఇవ్వాల్సింది',
    'Balance',
    'बाकी रकम',
    'பாக்கி',
  );
  static const amountUnclear = Msg(
    'ఎన్ని రూపాయలో అర్థం కాలేదు. మళ్ళీ చెప్పండి.',
    'The amount was not clear. Please say it again.',
    'कितने रुपये, समझ नहीं आया। फिर बोलिए।',
    'எவ்வளவு ரூபாய் என்று புரியவில்லை. மீண்டும் சொல்லுங்கள்.',
  );
  static const advanceTooBig = Msg(
    'అడ్వాన్స్ ధర కంటే ఎక్కువగా ఉంది. మళ్ళీ చెప్పండి.',
    'The advance is more than the price. Please say it again.',
    'एडवांस दाम से ज़्यादा है। फिर बोलिए।',
    'அட்வான்ஸ் விலையை விட அதிகம். மீண்டும் சொல்லுங்கள்.',
  );
  static const askPhotos = Msg(
    'ఫోటోలు తీయండి',
    'Take photos',
    'फोटो लीजिए',
    'போட்டோ எடுங்கள்',
  );
  static const photoCloth = Msg('బట్ట', 'Cloth', 'कपड़ा', 'துணி');
  static const photoDesign = Msg('డిజైన్', 'Design', 'डिज़ाइन', 'டிசைன்');
  static const photoSlip = Msg(
    'కాగితం చీటీ',
    'Paper slip',
    'कागज़ की पर्ची',
    'காகிதச் சீட்டு',
  );
  static const camera = Msg('కెమెరా', 'Camera', 'कैमरा', 'கேமரா');
  static const gallery = Msg('గ్యాలరీ', 'Gallery', 'गैलरी', 'கேலரி');
  static const photoFailed = Msg(
    'ఫోటో రాలేదు. మళ్ళీ ప్రయత్నించండి.',
    'The photo was not saved. Please try again.',
    'फोटो नहीं आई। फिर कोशिश करें।',
    'போட்டோ வரவில்லை. மீண்டும் முயற்சி செய்யுங்கள்.',
  );
  static const finished = Msg('పూర్తయింది', 'Done', 'पूरा हुआ', 'முடிந்தது');

  // Problems
  static const notHeard = Msg(
    'వినిపించలేదు. మళ్ళీ చెప్పండి.',
    'I did not hear that. Please say it again.',
    'सुनाई नहीं दिया। फिर बोलिए।',
    'கேட்கவில்லை. மீண்டும் சொல்லுங்கள்.',
  );
  static const useTouch = Msg(
    'మైక్ నొక్కి చెప్పండి, లేదా చేత్తో ఎంచుకోండి.',
    'Tap the mic to speak, or use touch.',
    'माइक दबाकर बोलिए, या हाथ से चुनें।',
    'மைக் தட்டிப் பேசுங்கள், அல்லது கையால் தேர்வு செய்யுங்கள்.',
  );
  static const notUnderstood = Msg(
    'అర్థం కాలేదు. మళ్ళీ చెప్పండి.',
    'I did not understand. Please say it again.',
    'समझ नहीं आया। फिर बोलिए।',
    'புரியவில்லை. மீண்டும் சொல்லுங்கள்.',
  );
  static const sayYesOrNo = Msg(
    'సరే అనండి, లేదా కాదు అనండి.',
    'Please say yes or no.',
    'हाँ बोलिए, या नहीं बोलिए।',
    'சரி என்று சொல்லுங்கள், அல்லது இல்லை என்று சொல்லுங்கள்.',
  );
  static const noInternet = Msg(
    'ఇంటర్నెట్ లేదు, అందుకే వినలేకపోతున్నాను. చేత్తో ఎంచుకోండి.',
    'No internet, so I cannot listen. Please use touch.',
    'इंटरनेट नहीं है, इसलिए सुन नहीं पा रहा। हाथ से चुनें।',
    'இன்டர்நெட் இல்லை, அதனால் கேட்க முடியவில்லை. கையால் தேர்வு செய்யுங்கள்.',
  );
  static const voiceFailed = Msg(
    'ఇప్పుడు వినలేకపోతున్నాను. చేత్తో ఎంచుకోండి.',
    'I cannot listen right now. Please use touch.',
    'अभी सुन नहीं पा रहा। हाथ से चुनें।',
    'இப்போது கேட்க முடியவில்லை. கையால் தேர்வு செய்யுங்கள்.',
  );
  static const micNotAllowed = Msg(
    'మైక్ అనుమతి లేదు. చేత్తో ఎంచుకోండి.',
    'The microphone is not allowed. Please use touch.',
    'माइक की अनुमति नहीं है। हाथ से चुनें।',
    'மைக் அனுமதி இல்லை. கையால் தேர்வு செய்யுங்கள்.',
  );
  static const dateInPast = Msg(
    'ఆ తేదీ అయిపోయింది. వేరే తేదీ చెప్పండి.',
    'That date has passed. Please say another date.',
    'वह तारीख निकल गई। दूसरी तारीख बोलिए।',
    'அந்த தேதி முடிந்துவிட்டது. வேறு தேதி சொல்லுங்கள்.',
  );
  static const noSuchDate = Msg(
    'అలాంటి తేదీ లేదు. మళ్ళీ చెప్పండి.',
    'There is no such date. Please say it again.',
    'ऐसी कोई तारीख नहीं है। फिर बोलिए।',
    'அப்படி ஒரு தேதி இல்லை. மீண்டும் சொல்லுங்கள்.',
  );
  static const dateTooFar = Msg(
    'ఆ తేదీ చాలా దూరంగా ఉంది. మళ్ళీ చెప్పండి.',
    'That date is too far away. Please say it again.',
    'वह तारीख बहुत दूर है। फिर बोलिए।',
    'அந்த தேதி ரொம்ப தூரம். மீண்டும் சொல்லுங்கள்.',
  );

  // Range check and teaching
  static const isItRight = Msg(
    'ఈ కొలత నిజమేనా?',
    'Is this measurement right?',
    'क्या यह नाप सही है?',
    'இந்த அளவு சரிதானா?',
  );
  static const unusual = Msg(
    'మామూలు కొలత కంటే తేడాగా ఉంది',
    'This is outside the usual range',
    'यह आम नाप से अलग है',
    'வழக்கமான அளவிலிருந்து மாறுபட்டது',
  );
  static const usual = Msg('మామూలుగా', 'Usual', 'आम तौर पर', 'வழக்கமாக');
  static const yesRight = Msg(
    'అవును, సరైనదే',
    'Yes, it is right',
    'हाँ, सही है',
    'ஆமாம், சரிதான்',
  );
  static const whichField = Msg(
    'అంటే ఏ కొలత?',
    'means which measurement?',
    'यानी कौन सा नाप?',
    'என்றால் எந்த அளவு?',
  );
  static const noneOfThese = Msg(
    'ఇవేవీ కావు',
    'None of these',
    'इनमें से कोई नहीं',
    'இவற்றில் எதுவும் இல்லை',
  );

  // Picker
  static const oneInch = Msg('ఇంచు', 'inch', 'इंच', 'இன்ச்');
  static const noSuchMeasure = Msg(
    'ఈ కొలత వద్దు',
    'Skip this one',
    'यह नाप नहीं चाहिए',
    'இந்த அளவு வேண்டாம்',
  );
  static const useValue = Msg(
    'ఈ కొలత పెట్టండి',
    'Use this',
    'यह नाप रखें',
    'இந்த அளவை வை',
  );
  static const slideTape = Msg(
    'టేపు జరపండి, లేదా కింద నొక్కండి',
    'Slide the tape or tap below',
    'फीता खिसकाएँ, या नीचे दबाएँ',
    'டேப்பை நகர்த்துங்கள், அல்லது கீழே தட்டுங்கள்',
  );

  // Order view
  static const order = Msg('ఆర్డర్', 'Order', 'ऑर्डर', 'ஆர்டர்');
  static const readAloud = Msg(
    'చదివి వినిపించండి',
    'Read aloud',
    'पढ़कर सुनाएँ',
    'படித்துக் காட்டு',
  );
  static const heardWords = Msg(
    'విన్న మాటలు',
    'Words that were heard',
    'सुने हुए शब्द',
    'கேட்ட வார்த்தைகள்',
  );
  static const photos = Msg('ఫోటోలు', 'Photos', 'फोटो', 'போட்டோக்கள்');
  static const range = Msg('సరిచూశారు', 'Checked', 'जाँचा हुआ', 'சரிபார்த்தது');

  // Settings
  static const language = Msg('భాష', 'Language', 'भाषा', 'மொழி');
  static const teachWords = Msg(
    'కొత్త మాటలు నేర్పండి',
    'Teach new words',
    'नए शब्द सिखाएँ',
    'புதிய வார்த்தை கற்பிக்க',
  );
  static const voiceCheck = Msg(
    'వాయిస్ పరీక్ష',
    'Voice check',
    'आवाज़ की जाँच',
    'குரல் சோதனை',
  );
  static const licences = Msg('లైసెన్సులు', 'Licences', 'लाइसेंस', 'உரிமங்கள்');

  // Dictionary
  static const unverified = Msg(
    'నిర్ధారించలేదు',
    'UNVERIFIED',
    'पक्का नहीं हुआ',
    'உறுதி செய்யவில்லை',
  );
  static const correctWord = Msg(
    'సరైన మాట',
    'Correct',
    'सही शब्द',
    'சரியான வார்த்தை',
  );
  static const deleteWord = Msg('తీసేయండి', 'Delete', 'हटाएँ', 'நீக்கு');
  static const addWord = Msg(
    'మాట కలపండి',
    'Add a word',
    'शब्द जोड़ें',
    'வார்த்தை சேர்',
  );
  static const whatDoYouSay = Msg(
    'మీరు ఏమంటారు?',
    'What do you call it?',
    'आप इसे क्या कहते हैं?',
    'நீங்கள் இதை எப்படிச் சொல்வீர்கள்?',
  );
  static const typeWord = Msg(
    'ఇక్కడ మాట రాయండి',
    'Type the word here',
    'यहाँ शब्द लिखें',
    'இங்கே வார்த்தை எழுதுங்கள்',
  );
  static const wordEmpty = Msg(
    'మాట చెప్పండి లేదా రాయండి',
    'Say or type a word',
    'शब्द बोलिए या लिखिए',
    'வார்த்தை சொல்லுங்கள் அல்லது எழுதுங்கள்',
  );
  static const wordIsNumber = Msg(
    'ఇది అంకె. కొలత పేరుగా వాడలేము.',
    'This is a number, so it cannot be a name.',
    'यह संख्या है। नाप का नाम नहीं हो सकता।',
    'இது எண். அளவின் பெயராக வைக்க முடியாது.',
  );
  static const wordUsed = Msg(
    'ఈ మాట ఇప్పటికే వేరే దానికి ఉంది. ఇక్కడికి మార్చాలా?',
    'This word already means something else. Move it here?',
    'यह शब्द पहले से किसी और के लिए है। यहाँ लाएँ?',
    'இந்த வார்த்தை வேறு ஒன்றுக்கு உள்ளது. இங்கே மாற்றவா?',
  );
  static const moveHere = Msg(
    'ఇక్కడికి మార్చండి',
    'Move it here',
    'यहाँ लाएँ',
    'இங்கே மாற்று',
  );
  static const deleteWordQuestion = Msg(
    'ఈ మాట తీసేయాలా?',
    'Delete this word?',
    'यह शब्द हटाएँ?',
    'இந்த வார்த்தையை நீக்கவா?',
  );

  // Voice check
  static const listening = Msg('వినడం', 'Listening', 'सुनना', 'கேட்பது');
  static const speaking = Msg('మాట్లాడడం', 'Speaking', 'बोलना', 'பேசுவது');
  static const ready = Msg(
    'సిద్ధంగా ఉంది',
    'Ready',
    'तैयार है',
    'தயாராக உள்ளது',
  );
  static const listenUntested = Msg(
    'ఉంది. కింద మైక్ నొక్కి పరీక్షించండి.',
    'Found. Tap the mic below to test it.',
    'मिला। नीचे माइक दबाकर जाँचें।',
    'உள்ளது. கீழே மைக் தட்டி சோதியுங்கள்.',
  );
  static const listenNeedsPermission = Msg(
    'మీ మాట వినడానికి మైక్ అనుమతి కావాలి.',
    'Permission is needed to use the microphone.',
    'आपकी आवाज़ सुनने के लिए माइक की अनुमति चाहिए।',
    'உங்கள் பேச்சைக் கேட்க மைக் அனுமதி வேண்டும்.',
  );
  static const listenBlocked = Msg(
    'మైక్ అనుమతి ఆపేశారు. సెట్టింగ్స్‌లో అనుమతి ఇవ్వండి.',
    'The microphone is blocked. Allow it in the phone settings.',
    'माइक की अनुमति बंद है। सेटिंग्स में अनुमति दें।',
    'மைக் அனுமதி நிறுத்தப்பட்டுள்ளது. செட்டிங்ஸில் அனுமதி கொடுங்கள்.',
  );
  static const listenNotInstalled = Msg(
    'ఈ ఫోన్‌లో మాట వినే Google యాప్ లేదు. దాన్ని ఇన్‌స్టాల్ చేయండి.',
    "Google's voice app is missing. Please install it.",
    'इस फोन में आवाज़ सुनने वाला Google ऐप नहीं है। उसे इंस्टॉल करें।',
    'இந்த போனில் குரல் கேட்கும் Google ஆப் இல்லை. அதை இன்ஸ்டால் செய்யுங்கள்.',
  );
  static const listenNoLanguage = Msg(
    'వినడానికి తెలుగు భాష లేదు. Google వాయిస్ యాప్‌లో తెలుగు కలపండి.',
    "English is missing for listening. Add it in Google's voice app.",
    'सुनने के लिए हिन्दी भाषा नहीं है। Google के वॉइस ऐप में हिन्दी जोड़ें।',
    'கேட்பதற்கு தமிழ் மொழி இல்லை. Google குரல் ஆப்பில் தமிழ் சேர்க்கவும்.',
  );
  static const speakNotInstalled = Msg(
    'ఈ ఫోన్‌లో మాట్లాడే Google యాప్ లేదు. దాన్ని ఇన్‌స్టాల్ చేయండి.',
    "Google's speaking app is missing. Please install it.",
    'इस फोन में बोलने वाला Google ऐप नहीं है। उसे इंस्टॉल करें।',
    'இந்த போனில் பேசும் Google ஆப் இல்லை. அதை இன்ஸ்டால் செய்யுங்கள்.',
  );
  static const speakNoLanguage = Msg(
    'మాట్లాడడానికి తెలుగు గొంతు లేదు. సెట్టింగ్స్‌లో తెలుగు కలపండి.',
    'The English voice is missing. Add it in the phone settings.',
    'बोलने के लिए हिन्दी आवाज़ नहीं है। सेटिंग्स में हिन्दी जोड़ें।',
    'பேசுவதற்கு தமிழ் குரல் இல்லை. செட்டிங்ஸில் தமிழ் சேர்க்கவும்.',
  );
  static const touchStillWorks = Msg(
    'వాయిస్ లేకపోయినా, అన్నీ చేత్తో చేయవచ్చు.',
    'Even without voice, everything works by touch.',
    'आवाज़ न हो तब भी सब कुछ हाथ से हो सकता है।',
    'குரல் இல்லாவிட்டாலும் எல்லாம் கையால் செய்யலாம்.',
  );
  static const allow = Msg(
    'అనుమతి ఇవ్వండి',
    'Allow',
    'अनुमति दें',
    'அனுமதி கொடு',
  );
  static const openSettings = Msg(
    'సెట్టింగ్స్ తెరవండి',
    'Open settings',
    'सेटिंग्स खोलें',
    'செட்டிங்ஸ் திற',
  );
  static const install = Msg(
    'ఇన్‌స్టాల్ చేయండి',
    'Install',
    'इंस्टॉल करें',
    'இன்ஸ்டால் செய்',
  );
  static const hearSample = Msg(
    'గొంతు వినండి',
    'Hear the voice',
    'आवाज़ सुनें',
    'குரலைக் கேட்க',
  );
  static const sampleSpeech = Msg(
    'నమస్కారం. నడుము ఇరవై ఎనిమిదిన్నర. సరేనా?',
    'Hello. Waist twenty eight and a half. Is it correct?',
    'नमस्ते। कमर साढ़े अट्ठाईस। ठीक है?',
    'வணக்கம். இடுப்பு இருபத்தி எட்டரை. சரியா?',
  );
  static const testMic = Msg(
    'మైక్ నొక్కి, ఒక కొలత చెప్పండి. ఉదాహరణ: నడుము ఇరవై ఎనిమిదిన్నర',
    'Tap the mic and say a measurement, for example: waist twenty eight and a half',
    'माइक दबाकर एक नाप बोलिए। जैसे: कमर साढ़े अट्ठाईस',
    'மைக் தட்டி ஒரு அளவு சொல்லுங்கள். உதாரணம்: இடுப்பு இருபத்தி எட்டரை',
  );
  static const heardAs = Msg('విన్నది', 'Heard', 'सुना', 'கேட்டது');
  static const understoodAs = Msg(
    'అర్థమైంది',
    'Understood',
    'समझा',
    'புரிந்தது',
  );
  static const nothingUnderstood = Msg(
    'కొలత అర్థం కాలేదు',
    'No measurement understood',
    'नाप समझ नहीं आया',
    'அளவு புரியவில்லை',
  );
  static const alsoPossible = Msg(
    'ఇలా కూడా వినిపించింది',
    'Other guesses',
    'ऐसा भी सुनाई दिया',
    'இப்படியும் கேட்டது',
  );

  static const today = Msg('ఈరోజు', 'Today', 'आज', 'இன்று');
  static const erase = Msg('చెరపండి', 'Erase', 'मिटाएँ', 'அழி');

  // Only spoken
  static const sayMeasures = Msg(
    'కొలతలు చెప్పండి. ఒక్కొక్కటి, లేదా అన్నీ కలిపి.',
    'Say the measurements. One by one, or all together.',
    'नाप बोलिए। एक एक करके, या सब एक साथ।',
    'அளவுகள் சொல்லுங்கள். ஒவ்வொன்றாக, அல்லது எல்லாம் சேர்த்து.',
  );
  static const touchToAnswer = Msg(
    'తెర మీద నొక్కండి.',
    'Please tap the screen.',
    'स्क्रीन पर दबाइए।',
    'திரையில் தட்டுங்கள்.',
  );
  static const missingMeasures = Msg(
    'ఇవ్వని కొలతలు',
    'Measurements not given',
    'नहीं दिए गए नाप',
    'கொடுக்காத அளவுகள்',
  );
  static const or = Msg('లేదా', 'or', 'या', 'அல்லது');

  static Msg howMuch(Msg field) => Msg(
    '${field.te} ఎంత?',
    '${field.en}?',
    '${field.hi} कितने इंच?',
    '${field.ta} எவ்வளவு?',
  );
  static Msg whichFieldFor(String word) => Msg(
    '“$word” ${whichField.te}',
    '“$word” ${whichField.en}',
    '“$word” ${whichField.hi}',
    '“$word” ${whichField.ta}',
  );
  static Msg rupees(int amount) => Msg(
    '$amount రూపాయలు',
    '$amount rupees',
    '$amount रुपये',
    '$amount ரூபாய்',
  );
}
