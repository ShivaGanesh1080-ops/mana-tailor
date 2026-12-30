import '../core/calendar_date.dart';
import '../core/rupees.dart';
import '../data/models.dart';
import 'lang.dart';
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
    'கஸ்டமர் பெயர் சொல்லுங்கள்',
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
    'புதிய கஸ்டமர்',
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
  static const voiceChoice = Msg(
    'ఎలా వినాలి?',
    'How should I listen?',
    'कैसे सुनूँ?',
    'எப்படிக் கேட்க வேண்டும்?',
  );
  static const phoneVoice = Msg(
    'ఫోన్ వాయిస్ (Google)',
    'Phone voice (Google)',
    'फ़ोन की आवाज़ (Google)',
    'போன் குரல் (Google)',
  );
  static const ownVoice = Msg(
    'యాప్ వాయిస్ (నెట్ వద్దు)',
    'App voice (no internet)',
    'ऐप की आवाज़ (बिना नेट)',
    'ஆப் குரல் (நெட் வேண்டாம்)',
  );
  static const voiceChoiceHelp = Msg(
    'రెండూ కింద పరీక్షించి, మీ మాట బాగా వినేది ఉంచండి.',
    'Try both below and keep the one that hears you better.',
    'नीचे दोनों आज़माएँ और जो आपको बेहतर सुने, वही रखें।',
    'கீழே இரண்டையும் சோதித்து, நன்றாகக் கேட்பதை வைத்துக்கொள்ளுங்கள்.',
  );
  static const addVoiceHelp = Msg(
    'తెలుగు వాయిస్ ఫైల్ కలిపితే, నెట్ లేకుండా ఈ యాప్ మీ మాట వింటుంది. మీ మాట ఫోన్ దాటి వెళ్ళదు.',
    'With an English voice file this app hears you without internet. '
        'Your voice never leaves the phone.',
    'हिन्दी वॉइस फ़ाइल जोड़ने पर यह ऐप बिना नेट के आपकी बात सुनेगा। आपकी आवाज़ फ़ोन से बाहर नहीं जाती।',
    'தமிழ் குரல் ஃபைல் சேர்த்தால், நெட் இல்லாமல் இந்த ஆப் நீங்கள் பேசுவதைக் கேட்கும். உங்கள் குரல் போனை விட்டு வெளியே போகாது.',
  );
  static const addVoice = Msg(
    'వాయిస్ ఫైల్ కలపండి',
    'Add a voice file',
    'वॉइस फ़ाइल जोड़ें',
    'குரல் ஃபைல் சேர்க்க',
  );
  static const addingVoice = Msg(
    'వాయిస్ ఫైల్ కలుపుతున్నాను. కొంచెం సమయం పడుతుంది.',
    'Adding the voice file. This takes a little while.',
    'वॉइस फ़ाइल जोड़ रहा हूँ। थोड़ा समय लगेगा।',
    'குரல் ஃபைலைச் சேர்க்கிறேன். கொஞ்சம் நேரம் ஆகும்.',
  );
  static const voiceAdded = Msg(
    'వాయిస్ ఫైల్ కలిసింది',
    'The voice file is added',
    'वॉइस फ़ाइल जुड़ गई',
    'குரல் ஃபைல் சேர்ந்தது',
  );
  static const removeVoice = Msg(
    'వాయిస్ ఫైల్ తీసేయండి',
    'Remove the voice file',
    'वॉइस फ़ाइल हटाएँ',
    'குரல் ஃபைலை நீக்க',
  );
  static const removeVoiceQuestion = Msg(
    'వాయిస్ ఫైల్ తీసేయాలా? ఆర్డర్లు అలాగే ఉంటాయి.',
    'Remove the voice file? Your orders stay.',
    'वॉइस फ़ाइल हटाएँ? ऑर्डर वैसे ही रहेंगे।',
    'குரல் ஃபைலை நீக்கவா? ஆர்டர்கள் அப்படியே இருக்கும்.',
  );
  static const voiceFileWrong = Msg(
    'ఇది మన టైలర్ వాయిస్ ఫైల్ కాదు. ఏమీ మారలేదు.',
    'This is not a Mana Tailor voice file. Nothing was changed.',
    'यह मन टेलर की वॉइस फ़ाइल नहीं है। कुछ नहीं बदला।',
    'இது மன டெய்லர் குரல் ஃபைல் அல்ல. எதுவும் மாறவில்லை.',
  );
  static const voiceFileNewer = Msg(
    'ఈ వాయిస్ ఫైల్ కొత్త యాప్ కోసం. ముందు యాప్ ని అప్డేట్ చేయండి.',
    'This voice file is for a newer app. Update the app first.',
    'यह वॉइस फ़ाइल नए ऐप के लिए है। पहले ऐप अपडेट करें।',
    'இந்த குரல் ஃபைல் புதிய ஆப்புக்கானது. முதலில் ஆப்பை புதுப்பியுங்கள்.',
  );
  static const voiceAddFailed = Msg(
    'వాయిస్ ఫైల్ కలపలేకపోయాను. ఫోన్ లో ఖాళీ స్థలం ఉందో చూడండి.',
    'The voice file could not be added. Check that the phone has free space.',
    'वॉइस फ़ाइल नहीं जुड़ी। देखें कि फ़ोन में खाली जगह है।',
    'குரல் ஃபைலைச் சேர்க்க முடியவில்லை. போனில் காலி இடம் உள்ளதா பாருங்கள்.',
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

  // Home, status, dates, customers, reminder
  static const stPending = Msg(
    'కుట్టాలి',
    'To stitch',
    'सिलना है',
    'தைக்க வேண்டும்',
  );
  static const stStitching = Msg(
    'కుడుతున్నాం',
    'Stitching',
    'सिल रहे हैं',
    'தைக்கிறோம்',
  );
  static const stReady = Msg('రెడీ', 'Ready', 'तैयार', 'ரெடி');
  static const stDelivered = Msg(
    'ఇచ్చేశాం',
    'Delivered',
    'दे दिया',
    'கொடுத்தாச்சு',
  );
  static const doStitching = Msg(
    'కుట్టడం మొదలైంది',
    'Stitching started',
    'सिलाई शुरू',
    'தைக்க ஆரம்பம்',
  );
  static const doReady = Msg(
    'రెడీ అయింది',
    'It is ready',
    'तैयार हो गया',
    'ரெடி ஆச்சு',
  );
  static const doDelivered = Msg(
    'కస్టమర్‌కి ఇచ్చాం',
    'Given to customer',
    'ग्राहक को दिया',
    'கொடுத்தாச்சு',
  );
  static const statusLabel = Msg(
    'పని ఎంతవరకు వచ్చింది',
    'How far the work is',
    'काम कहाँ तक हुआ',
    'வேலை எந்த நிலையில்',
  );
  static const undo = Msg(
    'వెనక్కి మార్చు',
    'Undo',
    'वापस बदलें',
    'திரும்ப மாற்று',
  );
  static const overdue = Msg('ఆలస్యమైనవి', 'Overdue', 'देर हो गई', 'தாமதமானவை');
  static const dueToday = Msg(
    'ఈరోజు ఇవ్వాల్సినవి',
    'To give today',
    'आज देने हैं',
    'இன்று கொடுக்க வேண்டியவை',
  );
  static const upcoming = Msg(
    'రాబోయేవి',
    'Coming up',
    'आने वाले',
    'வரப்போகிறவை',
  );
  static const noneToday = Msg(
    'ఈరోజు ఇవ్వాల్సినవి లేవు',
    'Nothing to give today',
    'आज कुछ नहीं देना',
    'இன்று கொடுக்க எதுவும் இல்லை',
  );
  static const tooMany = Msg(
    'ఈ రోజుకి ఆర్డర్లు ఎక్కువగా ఉన్నాయి',
    'This day has many orders',
    'इस दिन बहुत ऑर्डर हैं',
    'இந்த நாளில் ஆர்டர்கள் அதிகம்',
  );
  static const customers = Msg(
    'కస్టమర్లు',
    'Customers',
    'ग्राहक',
    'கஸ்டமர்கள்',
  );
  static const deliveredList = Msg(
    'ఇచ్చేసిన ఆర్డర్లు',
    'Delivered orders',
    'दिए हुए ऑर्डर',
    'கொடுத்த ஆர்டர்கள்',
  );
  static const changeDate = Msg(
    'తేదీ మార్చండి',
    'Change date',
    'तारीख बदलें',
    'தேதி மாற்று',
  );
  static const changeDateHelp = Msg(
    'ఇలా చెప్పండి: లక్ష్మి బ్లౌజ్ ఈరోజు అవ్వలేదు, రేపు ఇస్తాం',
    'Say it like this: Lakshmi blouse not finished today, will give tomorrow',
    'ऐसे बोलिए: लक्ष्मी का ब्लाउज़ आज नहीं हुआ, कल देंगे',
    'இப்படிச் சொல்லுங்கள்: லட்சுமி பிளவுஸ் இன்று முடியவில்லை, நாளை',
  );
  static const askWhichToMove = Msg(
    'ఏ ఆర్డర్ తేదీ మార్చాలి?',
    'Which order should move?',
    'किस ऑर्डर की तारीख बदलनी है?',
    'எந்த ஆர்டரின் தேதியை மாற்ற வேண்டும்?',
  );
  static const whichOne = Msg(
    'ఇందులో ఏది?',
    'Which one of these?',
    'इनमें से कौन सा?',
    'இதில் எது?',
  );
  static const askNewDate = Msg(
    'కొత్త డెలివరీ తేదీ చెప్పండి',
    'Say the new delivery date',
    'नई डिलीवरी तारीख बोलिए',
    'புதிய டெலிவரி தேதி சொல்லுங்கள்',
  );
  static const newDate = Msg(
    'కొత్త తేదీ',
    'New date',
    'नई तारीख',
    'புதிய தேதி',
  );
  static const oldDate = Msg(
    'పాత తేదీ',
    'Old date',
    'पुरानी तारीख',
    'பழைய தேதி',
  );
  static const askMove = Msg(
    'తేదీ మార్చాలా?',
    'Shall I change the date?',
    'तारीख बदल दूँ?',
    'தேதியை மாற்றவா?',
  );
  static const dateChanged = Msg(
    'తేదీ మార్చాను',
    'The date is changed',
    'तारीख बदल दी',
    'தேதியை மாற்றிவிட்டேன்',
  );
  static const sameDate = Msg(
    'ఆ ఆర్డర్‌కి ఇప్పటికే అదే తేదీ ఉంది',
    'That order already has this date',
    'उस ऑर्डर की यही तारीख है',
    'அந்த ஆர்டருக்கு அதே தேதிதான் உள்ளது',
  );
  static const noOpenOrders = Msg(
    'ఇవ్వాల్సిన ఆర్డర్లు లేవు',
    'There are no open orders',
    'कोई ऑर्डर बाकी नहीं है',
    'கொடுக்க வேண்டிய ஆர்டர்கள் இல்லை',
  );
  static const tellCustomer = Msg(
    'కస్టమర్‌కి చెప్పండి',
    'Tell the customer',
    'ग्राहक को बताइए',
    'வாடிக்கையாளரிடம் சொல்லுங்கள்',
  );
  static const askTell = Msg(
    'రెడీ అని రాశాను. కస్టమర్‌కి వాట్సాప్ పంపాలా?',
    'Marked ready. Send the customer a WhatsApp?',
    'तैयार लिख दिया। ग्राहक को व्हाट्सऐप भेजें?',
    'ரெடி என்று எழுதிவிட்டேன். வாட்ஸ்அப் அனுப்பவா?',
  );
  static const call = Msg('ఫోన్ చేయండి', 'Call', 'फोन करें', 'அழைக்க');
  static const whatsApp = Msg('వాట్సాప్', 'WhatsApp', 'व्हाट्सऐप', 'வாட்ஸ்அப்');
  static const sms = Msg(
    'మెసేజ్ (SMS)',
    'Message (SMS)',
    'मैसेज (SMS)',
    'மெசேஜ் (SMS)',
  );
  static const noWhatsApp = Msg(
    'ఈ ఫోన్‌లో వాట్సాప్ తెరవలేకపోయాను. మెసేజ్ పంపవచ్చు.',
    'WhatsApp could not be opened. You can send a message.',
    'व्हाट्सऐप नहीं खुला। मैसेज भेज सकते हैं।',
    'வாட்ஸ்அப் திறக்கவில்லை. மெசேஜ் அனுப்பலாம்.',
  );
  static const cannotOpen = Msg(
    'ఇది ఈ ఫోన్‌లో తెరవలేకపోయాను',
    'This could not be opened on this phone',
    'यह इस फोन पर नहीं खुला',
    'இந்த போனில் திறக்க முடியவில்லை',
  );
  static const addMobile = Msg(
    'ఫోన్ నంబర్ రాయండి',
    'Add mobile number',
    'फोन नंबर लिखें',
    'போன் நம்பர் சேர்க்க',
  );
  static const pressSend = Msg(
    'వాట్సాప్ తెరుచుకున్నాక, పంపే బటన్ మీరే నొక్కాలి',
    'When WhatsApp opens, you press Send yourself',
    'व्हाट्सऐप खुलने पर भेजने का बटन आप दबाएँ',
    'வாட்ஸ்அப் திறந்ததும் அனுப்பும் பட்டனை நீங்களே அழுத்துங்கள்',
  );
  static const morning = Msg(
    'శుభోదయం',
    'Good morning',
    'सुप्रभात',
    'காலை வணக்கம்',
  );
  static const askFinished = Msg(
    'అయిపోయిందా?',
    'Is it finished?',
    'हो गया?',
    'முடிந்ததா?',
  );
  static const notYet = Msg(
    'ఇంకా లేదు',
    'Not yet',
    'अभी नहीं',
    'இன்னும் இல்லை',
  );
  static const nextOrder = Msg('తర్వాతది', 'Next one', 'अगला', 'அடுத்தது');
  static const morningDone = Msg(
    'ఈరోజుకి అన్నీ చూశాం',
    'That is everything for today',
    'आज का सब देख लिया',
    'இன்றைக்கு எல்லாம் பார்த்தாச்சு',
  );
  static const findCustomer = Msg(
    'పేరు లేదా ఫోన్ నంబర్',
    'Name or mobile number',
    'नाम या फोन नंबर',
    'பெயர் அல்லது போன் நம்பர்',
  );
  static const nobodyFound = Msg(
    'ఎవరూ దొరకలేదు',
    'Nobody found',
    'कोई नहीं मिला',
    'யாரும் கிடைக்கவில்லை',
  );
  static const sameMeasures = Msg(
    'ఇవే కొలతలతో కొత్త ఆర్డర్',
    'New order, same sizes',
    'इसी नाप से नया ऑर्डर',
    'இதே அளவில் புதிய ஆர்டர்',
  );
  static const orderFor = Msg(
    'కొత్త ఆర్డర్',
    'New order',
    'नया ऑर्डर',
    'புதிய ஆர்டர்',
  );
  static const pastOrders = Msg(
    'ఇప్పటివరకు ఆర్డర్లు',
    'All orders',
    'अब तक के ऑर्डर',
    'இதுவரை ஆர்டர்கள்',
  );
  static const askReuse = Msg(
    'పోయినసారి కొలతలే వాడాలా?',
    'Use the sizes from last time?',
    'पिछली बार वाला नाप ही लें?',
    'போன முறை அளவுகளையே எடுக்கவா?',
  );
  static const newMeasures = Msg(
    'కొత్త కొలతలు',
    'New sizes',
    'नया नाप',
    'புதிய அளவுகள்',
  );
  static const lastTime = Msg(
    'పోయినసారి',
    'Last time',
    'पिछली बार',
    'போன முறை',
  );
  static const reminder = Msg(
    'ఉదయం గుర్తు చేయడం',
    'Morning reminder',
    'सुबह याद दिलाना',
    'காலை நினைவூட்டல்',
  );
  static const reminderTime = Msg(
    'రోజూ ఈ సమయానికి గుర్తు చేస్తాను',
    'Every day at this time',
    'रोज़ इस समय याद दिलाऊँगा',
    'தினமும் இந்த நேரத்தில் நினைவூட்டுவேன்',
  );
  static const reminderOn = Msg(
    'గుర్తు చేయండి',
    'Remind me',
    'याद दिलाएँ',
    'நினைவூட்டு',
  );
  static const reminderOff = Msg(
    'వద్దు',
    'No reminder',
    'नहीं चाहिए',
    'வேண்டாம்',
  );
  static const reminderBlocked = Msg(
    'గుర్తు చేయడానికి ఫోన్ అనుమతి కావాలి. ఇక్కడ నొక్కండి.',
    'The phone must allow reminders. Tap here.',
    'याद दिलाने के लिए फोन की अनुमति चाहिए। यहाँ दबाएँ।',
    'நினைவூட்ட போனின் அனுமதி வேண்டும். இங்கே அழுத்துங்கள்.',
  );
  static const reminderNote = Msg(
    'కొన్ని ఫోన్లలో బ్యాటరీ ఆదా వల్ల కొన్ని నిమిషాలు ఆలస్యం కావచ్చు',
    'Battery saving can delay it by some minutes',
    'बैटरी बचत से कुछ मिनट देर हो सकती है',
    'பேட்டரி சேமிப்பால் சில நிமிடம் தாமதமாகலாம்',
  );
  static const hour = Msg('గంట', 'Hour', 'घंटा', 'மணி');
  static const minute = Msg('నిమిషాలు', 'Minutes', 'मिनट', 'நிமிடம்');
  static const dayLimit = Msg(
    'ఒక రోజుకి ఎన్ని ఆర్డర్లు',
    'Orders for one day',
    'एक दिन के ऑर्डर',
    'ஒரு நாளுக்கு ஆர்டர்கள்',
  );
  static const dayLimitHelp = Msg(
    'ఒక రోజుకి ఇన్ని ఆర్డర్లు ఉంటే హెచ్చరిస్తాను',
    'I warn you when a day already has this many',
    'एक दिन में इतने ऑर्डर हों तो बताऊँगा',
    'ஒரு நாளில் இத்தனை இருந்தால் எச்சரிப்பேன்',
  );
  static const fractionStyle = Msg(
    'చిన్న కొలతలు ఎలా చెప్పాలి',
    'How to say small parts',
    'छोटे नाप कैसे बोलें',
    'சிறு அளவுகளை எப்படிச் சொல்ல',
  );
  static const orders = Msg('ఆర్డర్లు', 'orders', 'ऑर्डर', 'ஆர்டர்கள்');
  static const am = Msg('ఉదయం', 'Morning', 'सुबह', 'காலை');
  static const pm = Msg('సాయంత్రం', 'Evening', 'शाम', 'மாலை');

  static const money = Msg('డబ్బులు', 'Money', 'पैसे', 'பணம்');
  static const cash = Msg('నగదు', 'Cash', 'नकद', 'ரொக்கம்');
  static const upi = Msg('UPI', 'UPI', 'UPI', 'UPI');
  static const paidLabel = Msg('ఇచ్చినది', 'Paid', 'मिला', 'கொடுத்தது');
  static const takeMoney = Msg(
    'డబ్బు ఇచ్చారు',
    'Money received',
    'पैसे मिले',
    'பணம் வந்தது',
  );
  static const howPaid = Msg(
    'ఎలా ఇచ్చారు?',
    'How was it paid?',
    'कैसे दिए?',
    'எப்படிக் கொடுத்தார்கள்?',
  );
  static const howMuchPaid = Msg(
    'ఎన్ని రూపాయలు ఇచ్చారు?',
    'How many rupees were paid?',
    'कितने रुपये मिले?',
    'எவ்வளவு ரூபாய் கொடுத்தார்கள்?',
  );
  static const allPaid = Msg(
    'మొత్తం ఇచ్చేశారు',
    'Fully paid',
    'पूरा मिल गया',
    'முழுவதும் கொடுத்தாச்சு',
  );
  static const setPrice = Msg(
    'ధర రాయండి',
    'Set the price',
    'कीमत लिखें',
    'விலை எழுத',
  );
  static const removePayment = Msg(
    'ఇది తీసేయాలా?',
    'Remove this?',
    'इसे हटाएँ?',
    'இதை நீக்கவா?',
  );
  static const remove = Msg('తీసేయండి', 'Remove', 'हटाएँ', 'நீக்கு');
  static const priceBelowPaid = Msg(
    'ఇప్పటికే ఇచ్చిన డబ్బు కంటే ధర తక్కువగా ఉంది',
    'The price is less than what was already paid',
    'कीमत मिले हुए पैसे से कम है',
    'ஏற்கனவே கொடுத்ததை விட விலை குறைவு',
  );
  static const dateHistory = Msg(
    'తేదీ మార్పులు',
    'Date changes',
    'तारीख के बदलाव',
    'தேதி மாற்றங்கள்',
  );
  static const changeName = Msg(
    'పేరు మార్చండి',
    'Change name',
    'नाम बदलें',
    'பெயர் மாற்று',
  );
  static const changeMobile = Msg(
    'నంబర్ మార్చండి',
    'Change number',
    'नंबर बदलें',
    'நம்பர் மாற்று',
  );
  static const shopNameLabel = Msg(
    'షాపు పేరు',
    'Shop name',
    'दुकान का नाम',
    'கடையின் பெயர்',
  );
  static const shopNameHelp = Msg(
    'కస్టమర్‌కి పంపే మెసేజ్ చివర ఈ పేరు ఉంటుంది',
    'This name ends your messages to customers',
    'ग्राहक के मैसेज के अंत में यह नाम रहेगा',
    'வாடிக்கையாளருக்கு அனுப்பும் மெசேஜில் இந்தப் பெயர் இருக்கும்',
  );
  static const upiId = Msg(
    'ఫోన్‌పే QR (UPI)',
    'PhonePe QR (UPI)',
    'फ़ोनपे QR (UPI)',
    'போன்பே QR (UPI)',
  );
  static const upiEnter = Msg(
    'UPI ID రాయండి',
    'Enter the UPI ID',
    'UPI ID लिखें',
    'UPI ID எழுதுங்கள்',
  );
  static const upiWhy = Msg(
    'బట్ట రెడీ అయినప్పుడు, ఇవ్వాల్సిన డబ్బుకి QR కూడా వాట్సాప్‌లో వెళ్తుంది',
    'When a garment is ready, a QR for the balance goes with the WhatsApp',
    'कपड़ा तैयार होने पर बाकी रकम का QR भी व्हाट्सऐप में जाएगा',
    'துணி ரெடியானதும் பாக்கி பணத்துக்கான QR வாட்ஸ்அப்பில் செல்லும்',
  );
  static const upiHelp = Msg(
    'ఫోన్‌పేలో మీ ఫోటో నొక్కితే UPI ID కనిపిస్తుంది. ఉదా: name@ybl',
    'Tap your picture in PhonePe to see your UPI ID. Example: name@ybl',
    'फ़ोनपे में अपनी फ़ोटो दबाने पर UPI ID दिखेगी। जैसे: name@ybl',
    'போன்பேயில் உங்கள் படத்தை அழுத்தினால் UPI ID தெரியும். எ.கா: name@ybl',
  );
  static const upiWrong = Msg(
    'ఇది UPI ID కాదు. మధ్యలో @ ఉండాలి.',
    'This is not a UPI ID. It has an @ in the middle.',
    'यह UPI ID नहीं है। बीच में @ होना चाहिए।',
    'இது UPI ID இல்லை. நடுவில் @ இருக்க வேண்டும்.',
  );
  static const upiCheck = Msg(
    'వేరే ఫోన్‌తో ఒకసారి స్కాన్ చేసి, మీ పేరే వస్తుందో చూడండి',
    'Scan it once with another phone and check that your name appears',
    'दूसरे फ़ोन से एक बार स्कैन करके देखें कि आपका ही नाम आता है',
    'வேறு போனில் ஒருமுறை ஸ்கேன் செய்து உங்கள் பெயர் வருகிறதா பாருங்கள்',
  );
  static const withoutQr = Msg(
    'QR లేకుండా పంపండి',
    'Send without QR',
    'बिना QR भेजें',
    'QR இல்லாமல் அனுப்பு',
  );
  static const unusualKeep = Msg(
    'ఈ కొలత మామూలు కంటే వేరుగా ఉంది. సరైనదేనా?',
    'This size is unusual. Is it right?',
    'यह नाप सामान्य से अलग है। सही है?',
    'இந்த அளவு வழக்கத்தை விட வேறு. சரிதானா?',
  );

  static const designs = Msg('డిజైన్లు', 'Designs', 'डिज़ाइन', 'டிசைன்கள்');
  static const pickDesign = Msg(
    'ఏ డిజైన్?',
    'Which design?',
    'कौन सा डिज़ाइन?',
    'எந்த டிசைன்?',
  );
  static const fromDesigns = Msg(
    'మన డిజైన్లలో ఎంచుకోండి',
    'Choose from our designs',
    'अपने डिज़ाइन में से चुनें',
    'நம் டிசைன்களில் தேர்வு',
  );
  static const noDesigns = Msg(
    'ఇంకా డిజైన్లు చేర్చలేదు',
    'No designs added yet',
    'अभी कोई डिज़ाइन नहीं',
    'இன்னும் டிசைன் சேர்க்கவில்லை',
  );
  static const addDesign = Msg(
    'కొత్త డిజైన్ చేర్చండి',
    'Add a design',
    'नया डिज़ाइन जोड़ें',
    'புதிய டிசைன் சேர்க்க',
  );
  static const designName = Msg(
    'డిజైన్ పేరు',
    'Design name',
    'डिज़ाइन का नाम',
    'டிசைன் பெயர்',
  );
  static const designNameNeeded = Msg(
    'డిజైన్ పేరు రాయండి',
    'Write a name for the design',
    'डिज़ाइन का नाम लिखें',
    'டிசைன் பெயர் எழுதுங்கள்',
  );
  static const deleteDesign = Msg(
    'ఈ డిజైన్ తీసేయాలా? ఆర్డర్లు అలాగే ఉంటాయి.',
    'Remove this design? Orders stay as they are.',
    'यह डिज़ाइन हटाएँ? ऑर्डर वैसे ही रहेंगे।',
    'இந்த டிசைனை நீக்கவா? ஆர்டர்கள் அப்படியே இருக்கும்.',
  );
  static const drawing = Msg(
    'బొమ్మలో కొలతలు చూడండి',
    'See the sizes on a drawing',
    'चित्र पर नाप देखें',
    'படத்தில் அளவுகள் பார்க்க',
  );
  static const onlyPicture = Msg(
    'ఇది చూడటానికి మాత్రమే. కటింగ్ ప్యాటర్న్ కాదు.',
    'Visual reference only, not a cutting pattern.',
    'यह सिर्फ देखने के लिए है, कटिंग पैटर्न नहीं।',
    'இது பார்க்க மட்டுமே. கட்டிங் பேட்டர்ன் அல்ல.',
  );
  static const viewFront = Msg('ముందు', 'Front', 'आगे', 'முன்');
  static const viewBack = Msg('వెనుక', 'Back', 'पीछे', 'பின்');
  static const viewPant = Msg('ప్యాంటు', 'Pant', 'पैंट', 'பேண்ட்');
  static const tapNumber = Msg(
    'మార్చాలంటే ఆ కొలత మీద నొక్కండి',
    'Tap a number to change it',
    'बदलने के लिए नाप पर दबाएँ',
    'மாற்ற அந்த அளவை அழுத்துங்கள்',
  );
  static const neckShape = Msg(
    'మెడ ఆకారం',
    'Neck shape',
    'गले का आकार',
    'கழுத்து வடிவம்',
  );
  static const sleeveShape = Msg('చేతుల రకం', 'Sleeves', 'बाजू', 'கை வகை');
  static const neckRound = Msg('గుండ్రం', 'Round', 'गोल', 'வட்டம்');
  static const neckSquare = Msg('చతురస్రం', 'Square', 'चौकोर', 'சதுரம்');
  static const neckV = Msg('V మెడ', 'V neck', 'वी गला', 'V கழுத்து');
  static const neckDeep = Msg('లోతైన U', 'Deep U', 'गहरा यू', 'ஆழமான U');
  static const neckBoat = Msg('బోట్ నెక్', 'Boat neck', 'बोट नेक', 'போட் நெக்');
  static const neckHeart = Msg(
    'హార్ట్ షేప్',
    'Sweetheart',
    'स्वीटहार्ट',
    'ஹார்ட் வடிவம்',
  );
  static const neckKeyhole = Msg(
    'డ్రాప్ (కీహోల్)',
    'Keyhole',
    'कीहोल',
    'கீஹோல்',
  );
  static const sleeveNone = Msg(
    'చేతులు లేవు',
    'Sleeveless',
    'बिना बाजू',
    'கை இல்லை',
  );
  static const sleeveShort = Msg(
    'పొట్టి చేతులు',
    'Short',
    'छोटी बाजू',
    'குட்டை கை',
  );
  static const sleeveElbow = Msg(
    'మోచేతి వరకు',
    'Elbow length',
    'कोहनी तक',
    'முழங்கை வரை',
  );
  static const sleeveFull = Msg(
    'పూర్తి చేతులు',
    'Full length',
    'पूरी बाजू',
    'முழு கை',
  );
  static const editFields = Msg(
    'కొలతల పేర్లు మార్చండి',
    'Edit the measurements',
    'नाप की सूची बदलें',
    'அளவுகளின் பட்டியல்',
  );
  static const newField = Msg(
    'కొత్త కొలత చేర్చండి',
    'Add a measurement',
    'नया नाप जोड़ें',
    'புதிய அளவு சேர்க்க',
  );
  static const newFieldHelp = Msg(
    'ఈ పేరు చెప్తే ఆ కొలత అర్థమవుతుంది',
    'Saying this name will mean this measurement',
    'यह नाम बोलने पर यही नाप समझा जाएगा',
    'இந்தப் பெயரைச் சொன்னால் இந்த அளவு புரியும்',
  );
  static const fieldOff = Msg(
    'ఇప్పుడు వాడటం లేదు',
    'Not used now',
    'अभी इस्तेमाल में नहीं',
    'இப்போது பயன்படுத்தவில்லை',
  );
  static const turnOff = Msg(
    'ఇది అడగవద్దు',
    'Do not ask for this',
    'यह न पूछें',
    'இதைக் கேட்க வேண்டாம்',
  );
  static const turnOn = Msg(
    'మళ్ళీ అడగండి',
    'Ask for this again',
    'फिर से पूछें',
    'மீண்டும் கேட்க',
  );
  static const moveUp = Msg(
    'పైకి జరపండి',
    'Move up',
    'ऊपर करें',
    'மேலே நகர்த்து',
  );
  static const rangeHelp = Msg(
    'ఇంతకంటే తక్కువ లేదా ఎక్కువ చెప్తే, సరైనదేనా అని అడుగుతాను',
    'Outside this range I ask whether it is right',
    'इससे कम या ज़्यादा हो तो पूछूँगा कि सही है?',
    'இதற்கு வெளியே இருந்தால் சரியா என்று கேட்பேன்',
  );
  static const smallest = Msg(
    'అతి తక్కువ (ఇంచులు)',
    'Smallest (inches)',
    'सबसे कम (इंच)',
    'மிகக் குறைவு (இன்ச்)',
  );
  static const largest = Msg(
    'అతి ఎక్కువ (ఇంచులు)',
    'Largest (inches)',
    'सबसे ज़्यादा (इंच)',
    'மிக அதிகம் (இன்ச்)',
  );

  static const backup = Msg('బ్యాకప్', 'Backup', 'बैकअप', 'பேக்கப்');
  static const backupReminder = Msg(
    'వారం అయింది. బ్యాకప్ తీయండి.',
    'It has been a week. Please make a backup.',
    'एक हफ़्ता हो गया। बैकअप लें।',
    'ஒரு வாரம் ஆகிவிட்டது. பேக்கப் எடுங்கள்.',
  );
  static const backupHelp = Msg(
    'ఫోన్ పోయినా పాడైనా, ఈ ఫైల్ ఉంటే అన్ని ఆర్డర్లు తిరిగి వస్తాయి. ఫైల్ ని వాట్సాప్ లేదా డ్రైవ్ లో దాచుకోండి.',
    'If the phone is lost or broken, this file brings all orders back. Keep it in WhatsApp or Drive.',
    'फ़ोन खो जाए या खराब हो जाए, तो इस फ़ाइल से सारे ऑर्डर वापस आ जाएँगे। इसे व्हाट्सऐप या ड्राइव में रखें।',
    'போன் தொலைந்தாலும் பழுதானாலும், இந்த ஃபைலால் எல்லா ஆர்டர்களும் திரும்ப வரும். வாட்ஸ்அப் அல்லது டிரைவில் வையுங்கள்.',
  );
  static const backupPrivate = Msg(
    'ఇందులో కస్టమర్ల పేర్లు, నంబర్లు ఉంటాయి. ఇంట్లో వాళ్ళకే పంపండి.',
    'It holds customer names and numbers. Send it only to family.',
    'इसमें ग्राहकों के नाम और नंबर हैं। सिर्फ घरवालों को भेजें।',
    'இதில் கஸ்டமர் பெயர்களும் எண்களும் உள்ளன. குடும்பத்தினருக்கு மட்டும் அனுப்புங்கள்.',
  );
  static const makeBackup = Msg(
    'బ్యాకప్ తీయండి',
    'Make a backup',
    'बैकअप लें',
    'பேக்கப் எடுக்க',
  );
  static const makingBackup = Msg(
    'బ్యాకప్ తీస్తున్నాను. ఆగండి.',
    'Making the backup. Please wait.',
    'बैकअप ले रहा हूँ। रुकिए।',
    'பேக்கப் எடுக்கிறேன். காத்திருங்கள்.',
  );
  static const backupSaved = Msg(
    'ఫైల్ ని పంపారా లేదా దాచారా?',
    'Did you send or save the file?',
    'क्या फ़ाइल भेज दी या रख ली?',
    'ஃபைலை அனுப்பினீர்களா அல்லது சேமித்தீர்களா?',
  );
  static const backupYes = Msg(
    'అవును, దాచాను',
    'Yes, it is safe',
    'हाँ, रख ली',
    'ஆம், சேமித்தேன்',
  );
  static const backupAgain = Msg(
    'లేదు, మళ్ళీ పంపండి',
    'No, send again',
    'नहीं, फिर भेजें',
    'இல்லை, மீண்டும் அனுப்பு',
  );
  static const backupDone = Msg(
    'బ్యాకప్ అయింది',
    'Backup is done',
    'बैकअप हो गया',
    'பேக்கப் ஆகிவிட்டது',
  );
  static const backupFailed = Msg(
    'బ్యాకప్ తీయలేకపోయాను. ఫోన్ లో ఖాళీ ఉందో చూసి మళ్ళీ ప్రయత్నించండి.',
    'The backup could not be made. Check that the phone has free space and try again.',
    'बैकअप नहीं हो पाया। फ़ोन में जगह देखकर फिर कोशिश करें।',
    'பேக்கப் எடுக்க முடியவில்லை. போனில் இடம் உள்ளதா பார்த்து மீண்டும் முயலுங்கள்.',
  );
  static const lastBackupLabel = Msg(
    'చివరి బ్యాకప్',
    'Last backup',
    'पिछला बैकअप',
    'கடைசி பேக்கப்',
  );
  static const noBackup = Msg(
    'ఇంకా తీయలేదు',
    'None yet',
    'अभी तक नहीं',
    'இன்னும் இல்லை',
  );
  static const restore = Msg(
    'బ్యాకప్ నుంచి తిరిగి తెండి',
    'Bring back from a backup',
    'बैकअप से वापस लाएँ',
    'பேக்கப்பிலிருந்து மீட்க',
  );
  static const readingBackup = Msg(
    'ఫైల్ చూస్తున్నాను. ఆగండి.',
    'Checking the file. Please wait.',
    'फ़ाइल देख रहा हूँ। रुकिए।',
    'ஃபைலைப் பார்க்கிறேன். காத்திருங்கள்.',
  );
  static const restoreQuestion = Msg(
    'ఇవి తిరిగి తేవాలా?',
    'Bring these back?',
    'क्या इन्हें वापस लाएँ?',
    'இவற்றை மீட்கவா?',
  );
  static const restoreWarning = Msg(
    'ఇప్పుడు ఫోన్ లో ఉన్న ఆర్డర్ల బదులు ఇవి వస్తాయి',
    'These will replace the orders on the phone now',
    'अभी फ़ोन में जो ऑर्डर हैं, उनकी जगह ये आ जाएँगे',
    'இப்போது போனில் உள்ள ஆர்டர்களுக்குப் பதிலாக இவை வரும்',
  );
  static const restoreYes = Msg(
    'అవును, తెండి',
    'Yes, bring back',
    'हाँ, वापस लाएँ',
    'ஆம், மீட்கவும்',
  );
  static const restoreNo = Msg('వద్దు', 'No', 'नहीं', 'வேண்டாம்');
  static const restoring = Msg(
    'తిరిగి తెస్తున్నాను. ఫోన్ ఆపకండి.',
    'Bringing everything back. Do not close the app.',
    'वापस ला रहा हूँ। ऐप बंद न करें।',
    'மீட்கிறேன். ஆப்பை மூட வேண்டாம்.',
  );
  static const restored = Msg(
    'అన్నీ తిరిగి వచ్చాయి',
    'Everything is back',
    'सब वापस आ गया',
    'எல்லாம் திரும்ப வந்தது',
  );
  static const restoreFailed = Msg(
    'తిరిగి తేలేకపోయాను. ఫోన్ లో ఉన్నవి అలాగే ఉన్నాయి.',
    'It could not be brought back. What was on the phone is unchanged.',
    'वापस नहीं ला पाया। फ़ोन का डेटा वैसा ही है।',
    'மீட்க முடியவில்லை. போனில் உள்ளவை அப்படியே உள்ளன.',
  );
  static const fileNotOurs = Msg(
    'ఇది మన టైలర్ బ్యాకప్ ఫైల్ కాదు. ఏమీ మారలేదు.',
    'This is not a Mana Tailor backup. Nothing was changed.',
    'यह मन टेलर की बैकअप फ़ाइल नहीं है। कुछ नहीं बदला।',
    'இது மன டெய்லர் பேக்கப் அல்ல. எதுவும் மாறவில்லை.',
  );
  static const fileDamaged = Msg(
    'ఈ ఫైల్ పాడైంది. ఏమీ మారలేదు. వేరే ఫైల్ చూడండి.',
    'This file is damaged. Nothing was changed. Try another file.',
    'यह फ़ाइल खराब है। कुछ नहीं बदला। दूसरी फ़ाइल देखें।',
    'இந்த ஃபைல் பழுதாகியுள்ளது. எதுவும் மாறவில்லை. வேறு ஃபைலைப் பாருங்கள்.',
  );
  static const fileNewer = Msg(
    'ఇది కొత్త యాప్ లో తీసిన బ్యాకప్. ముందు యాప్ ని అప్డేట్ చేయండి.',
    'This backup is from a newer app. Update the app first.',
    'यह नए ऐप का बैकअप है। पहले ऐप अपडेट करें।',
    'இது புதிய ஆப்பின் பேக்கப். முதலில் ஆப்பை புதுப்பியுங்கள்.',
  );
  static const beforeRestore = Msg(
    'ఇంతకుముందు ఉన్నవి మళ్ళీ తెండి',
    'Go back to what was here before',
    'पहले जो था, वह वापस लाएँ',
    'முன்பு இருந்ததை மீட்க',
  );
  static const photosLabel = Msg('ఫోటోలు', 'Photos', 'फ़ोटो', 'போட்டோக்கள்');

  static Msg status(OrderStatus s) => switch (s) {
    OrderStatus.pending => stPending,
    OrderStatus.stitching => stStitching,
    OrderStatus.ready => stReady,
    OrderStatus.delivered => stDelivered,
  };

  /// What the button that moves an order to [s] says.
  static Msg moveTo(OrderStatus s) => switch (s) {
    OrderStatus.pending => stPending,
    OrderStatus.stitching => doStitching,
    OrderStatus.ready => doReady,
    OrderStatus.delivered => doDelivered,
  };

  static Msg daysLate(int n) => Msg(
    '$n రోజులు ఆలస్యం',
    n == 1 ? '1 day late' : '$n days late',
    '$n दिन देर',
    '$n நாள் தாமதம்',
  );

  // Style, price from last time, and kinds of garment that are new.
  static const styleLabel = Msg('మోడల్', 'Style', 'मॉडल', 'மாடல்');
  static const noStyle = Msg('మామూలు', 'Ordinary', 'साधारण', 'சாதாரணம்');
  static Msg askStyle(Msg garment) => Msg(
    'ఏ మోడల్ ${garment.te}?',
    'What style of ${garment.en}?',
    'कौन सा मॉडल ${garment.hi}?',
    'எந்த மாடல் ${garment.ta}?',
  );
  static const typeStyle = Msg(
    'మోడల్ రాయండి',
    'Type the style',
    'मॉडल लिखिए',
    'மாடலை எழுதுங்கள்',
  );
  static const styleExample = Msg(
    'ఉదాహరణ: రౌండ్ నెక్, బోట్ నెక్, ప్రిన్సెస్ కట్.',
    'For example: round neck, boat neck, princess cut.',
    'जैसे: राउंड नेक, बोट नेक, प्रिंसेस कट।',
    'உதாரணம்: ரவுண்ட் நெக், போட் நெக், பிரின்சஸ் கட்.',
  );
  static Msg askPriceOf(Msg title) => Msg(
    '${title.te} ధర ఎంత?',
    'What is the price of the ${title.en}?',
    '${title.hi} का दाम कितना है?',
    '${title.ta} விலை எவ்வளவு?',
  );
  static const lastPriceLabel = Msg(
    'పోయినసారి ధర',
    'Price last time',
    'पिछली बार का दाम',
    'போன தடவை விலை',
  );
  static const askSamePrice = Msg(
    'ఈసారి కూడా ఇదే ధరా?',
    'The same price this time?',
    'इस बार भी यही दाम?',
    'இந்த தடவையும் இதே விலையா?',
  );
  static const newPrice = Msg('కొత్త ధర', 'New price', 'नया दाम', 'புதிய விலை');
  static const priceLater = Msg(
    'ధర తర్వాత',
    'Price later',
    'दाम बाद में',
    'விலை பிறகு',
  );
  static Msg isNewGarment(String word) => Msg(
    '“$word” కొత్త రకమా?',
    'Is “$word” a new kind of garment?',
    'क्या “$word” नया कपड़ा है?',
    '“$word” புதிய வகையா?',
  );
  static const yesNewGarment = Msg(
    'అవును, కొత్త రకం',
    'Yes, a new kind',
    'हाँ, नया है',
    'ஆமாம், புதிய வகை',
  );
  static const sayAgain = Msg(
    'కాదు, మళ్ళీ చెప్తా',
    'No, I will say it again',
    'नहीं, फिर से बोलूँगा',
    'இல்லை, மறுபடி சொல்கிறேன்',
  );
  static const itMeans = Msg(
    'లేదా ఇది వీటిలో ఒకటా?',
    'Or is it one of these?',
    'या इनमें से कोई है?',
    'அல்லது இவற்றில் ஒன்றா?',
  );
  static const newGarment = Msg(
    'కొత్త రకం',
    'New kind of garment',
    'नया कपड़ा',
    'புதிய வகை',
  );
  static const askNewGarment = Msg(
    'కొత్త రకం పేరు చెప్పండి',
    'Say the name of the new garment',
    'नए कपड़े का नाम बताइए',
    'புதிய வகையின் பெயரைச் சொல்லுங்கள்',
  );
  static Msg whichSizes(String garment) => Msg(
    '$garment కి ఏ కొలతలు కావాలి?',
    'Which sizes does the $garment need?',
    '$garment के लिए कौन से नाप चाहिए?',
    '$garment க்கு எந்த அளவுகள் வேண்டும்?',
  );
  static const saySizes = Msg(
    'కొలతల పేర్లు చెప్పండి. అయ్యాక “అంతే” అనండి.',
    'Say the names of the sizes. Then say “done”.',
    'नापों के नाम बोलिए। फिर “बस” कहिए।',
    'அளவுகளின் பெயர்களைச் சொல்லுங்கள். முடிந்ததும் “போதும்” சொல்லுங்கள்.',
  );
  static const moreSizes = Msg(
    'ఇంకా ఏమైనా? లేకపోతే “అంతే” అనండి.',
    'Any more? If not, say “done”.',
    'और कुछ? नहीं तो “बस” कहिए।',
    'வேறு ஏதாவது? இல்லையென்றால் “போதும்” சொல்லுங்கள்.',
  );
  static const pickOneSize = Msg(
    'కనీసం ఒక కొలత కావాలి.',
    'At least one size is needed.',
    'कम से कम एक नाप चाहिए।',
    'குறைந்தது ஒரு அளவு வேண்டும்.',
  );
  static const garmentHelp = Msg(
    '“రౌండ్ నెక్ బ్లౌజ్” అని మోడల్ కూడా కలిపి చెప్పవచ్చు.',
    'You can say the style too: “round neck blouse”.',
    'मॉडल भी साथ बोल सकते हैं: “राउंड नेक ब्लाउज़”।',
    'மாடலையும் சேர்த்து சொல்லலாம்: “ரவுண்ட் நெக் பிளவுஸ்”.',
  );
  static const hideGarment = Msg(
    'ఈ రకం వాడను',
    'I do not make this',
    'यह कपड़ा नहीं सिलते',
    'இந்த வகை தைப்பதில்லை',
  );
  static const showGarment = Msg(
    'ఈ రకం మళ్ళీ వాడతా',
    'I make this again',
    'यह कपड़ा फिर सिलेंगे',
    'இந்த வகையை மீண்டும் தைக்கிறேன்',
  );

  // The page where the app learns how one person says things.
  static const teachMe = Msg(
    'నా మాట నేర్చుకో',
    'Learn my voice',
    'मेरी आवाज़ सीखो',
    'என் பேச்சைக் கற்றுக்கொள்',
  );
  static const teachMeHelp = Msg(
    'చూపించిన మాటను మీరు మామూలుగా ఎలా అంటారో అలాగే చెప్పండి. ఫోన్‌కి ఎలా వినిపించిందో యాప్ గుర్తుంచుకుంటుంది.',
    'Say each word the way you normally do. The app remembers how the phone hears you.',
    'हर शब्द वैसे ही बोलिए जैसे रोज़ बोलते हैं। फ़ोन को जैसा सुनाई देता है, ऐप उसे याद रखता है।',
    'ஒவ்வொரு வார்த்தையையும் வழக்கம்போல் சொல்லுங்கள். ஃபோனுக்கு எப்படிக் கேட்கிறதோ அதை ஆப் நினைவில் வைக்கும்.',
  );
  static Msg sayWord(Msg word) => Msg(
    '“${word.te}” అని చెప్పండి',
    'Say “${word.en}”',
    '“${word.hi}” बोलिए',
    '“${word.ta}” என்று சொல்லுங்கள்',
  );
  static const lessonSizes = Msg('కొలతలు', 'Sizes', 'नाप', 'அளவுகள்');
  static const lessonGarments = Msg(
    'బట్టల రకాలు',
    'Garments',
    'कपड़े',
    'துணி வகைகள்',
  );
  static const lessonStyles = Msg('మోడళ్ళు', 'Styles', 'मॉडल', 'மாடல்கள்');
  static const lessonNumbers = Msg(
    'పావు, అర, ముప్పావు',
    'Quarter, half and eighths',
    'पाव, आधा, पौन',
    'கால், அரை, முக்கால்',
  );
  static const lessonKnown = Msg(
    'సరిగ్గా అర్థమైంది',
    'Understood',
    'ठीक समझा',
    'சரியாகப் புரிந்தது',
  );
  static const lessonLearned = Msg(
    'గుర్తుంచుకున్నాను',
    'I will remember this',
    'याद रखूँगा',
    'நினைவில் வைத்துக்கொண்டேன்',
  );
  static Msg lessonTaken(Msg other) => Msg(
    'నాకు “${other.te}” అని వినిపించింది. మళ్ళీ చెప్పండి.',
    'I heard “${other.en}”. Please say it again.',
    'मुझे “${other.hi}” सुनाई दिया। फिर से बोलिए।',
    'எனக்கு “${other.ta}” என்று கேட்டது. மறுபடி சொல்லுங்கள்.',
  );
  static const lessonDone = Msg(
    'అయిపోయింది. ధన్యవాదాలు!',
    'All done. Thank you!',
    'हो गया। धन्यवाद!',
    'முடிந்தது. நன்றி!',
  );
  static Msg rememberThis(String word) => Msg(
    '“$word” అని వినిపించింది. ఇలాగే గుర్తుంచుకోనా?',
    'I heard “$word”. Shall I remember it?',
    '“$word” सुनाई दिया। क्या इसे याद रखूँ?',
    '“$word” என்று கேட்டது. இதை நினைவில் வைக்கவா?',
  );
  static const sayItAgain = Msg(
    'మళ్ళీ చెప్తా',
    'Say it again',
    'फिर बोलूँगा',
    'மறுபடி சொல்கிறேன்',
  );
  static Msg stepOf(int at, int all) =>
      Msg('$all లో $at', '$at of $all', '$all में से $at', '$all இல் $at');
  static const late = Msg('ఆలస్యం', 'Late', 'देर', 'தாமதம்');
  // Ask anything
  static const askButton = Msg(
    'అడగండి లేదా చెప్పండి',
    'Ask or tell',
    'पूछिए या बताइए',
    'கேளுங்கள் அல்லது சொல்லுங்கள்',
  );
  static const askAnything = Msg(
    'ఏమి కావాలి? చెప్పండి',
    'What do you need?',
    'क्या चाहिए? बोलिए',
    'என்ன வேண்டும்? சொல்லுங்கள்',
  );
  static const forExample = Msg(
    'ఇలా చెప్పవచ్చు:',
    'You can say:',
    'ऐसे बोल सकते हैं:',
    'இப்படிச் சொல்லலாம்:',
  );
  static const askExamples = [
    Msg(
      'ఈరోజు ఏమి ఇవ్వాలి?',
      'What is due today?',
      'आज क्या देना है?',
      'இன்று என்ன கொடுக்கணும்?',
    ),
    Msg(
      'లక్ష్మి ఆర్డర్ ఎప్పుడు?',
      'When is the Lakshmi order?',
      'लक्ष्मी का ऑर्डर कब है?',
      'லட்சுமி ஆர்டர் எப்போ?',
    ),
    Msg(
      'లక్ష్మి ఎంత ఇవ్వాలి?',
      'How much does Lakshmi owe?',
      'लक्ष्मी के कितने बाकी हैं?',
      'லட்சுமி எவ்வளவு பாக்கி?',
    ),
    Msg(
      'లక్ష్మి 500 ఇచ్చింది',
      'Lakshmi paid 500',
      'लक्ष्मी ने 500 दिए',
      'லட்சுமி 500 கொடுத்தாங்க',
    ),
    Msg(
      'లక్ష్మి బ్లౌజ్ రెడీ',
      'Lakshmi blouse ready',
      'लक्ष्मी का ब्लाउज तैयार',
      'லட்சுமி பிளவுஸ் ரெடி',
    ),
    Msg(
      'లక్ష్మి ఆర్డర్ తీసేయ్',
      'Delete the Lakshmi order',
      'लक्ष्मी का ऑर्डर हटाओ',
      'லட்சுமி ஆர்டர் நீக்கு',
    ),
  ];
  static const askHelp = Msg(
    'అర్థం కాలేదు. కస్టమర్ పేరుతో చెప్పండి.',
    'I did not understand. Say it with the customer\'s name.',
    'समझ नहीं आया। ग्राहक के नाम के साथ बोलिए।',
    'புரியவில்லை. கஸ்டமர் பெயருடன் சொல்லுங்கள்.',
  );
  static Msg noOrderOf(String name) => Msg(
    '“$name” పేరుతో ఆర్డర్ దొరకలేదు.',
    'There is no order for “$name”.',
    '“$name” नाम का ऑर्डर नहीं मिला।',
    '“$name” பெயரில் ஆர்டர் இல்லை.',
  );
  static Msg ordersOn(CalendarDate d) =>
      Msg.build((l) => '${d.weekdayName(l)}, ${d.dayMonth(l)}');
  static const readyOrders = Msg(
    'రెడీగా ఉన్నవి',
    'Ready orders',
    'तैयार ऑर्डर',
    'ரெடியான ஆர்டர்கள்',
  );
  static const stillToCome = Msg(
    'రావాల్సిన డబ్బులు',
    'Money still to come',
    'आने वाले पैसे',
    'வர வேண்டிய பணம்',
  );
  static Msg foundOrders(int n) =>
      Msg('$n ఆర్డర్లు', '$n orders', '$n ऑर्डर', '$n ஆர்டர்கள்');
  static const noPriceYet = Msg(
    'ధర ఇంకా రాయలేదు',
    'No price yet',
    'दाम अभी नहीं लिखा',
    'விலை இன்னும் எழுதவில்லை',
  );
  static const nothingToPay = Msg(
    'ఇవ్వాల్సిన డబ్బులు లేవు, లేదా ధర రాయలేదు',
    'Nothing is owed, or there is no price yet',
    'कुछ बाकी नहीं, या दाम नहीं लिखा',
    'பாக்கி இல்லை, அல்லது விலை எழுதவில்லை',
  );
  static const moreThanBalance = Msg(
    'ఇవ్వాల్సిన దానికంటే ఎక్కువ చెప్పారు',
    'That is more than what is owed',
    'यह बाकी रकम से ज़्यादा है',
    'பாக்கியை விட அதிகம்',
  );
  static const alreadyDone = Msg(
    'ఇది ముందే అయిపోయింది',
    'That is already done',
    'यह पहले ही हो चुका है',
    'இது ஏற்கனவே முடிந்தது',
  );
  static Msg askStatus(OrderStatus s) => Msg.build(
    (l) => switch (l) {
      Lang.te => '“${status(s).of(l)}” అని రాయాలా?',
      Lang.en => 'Mark as “${status(s).of(l)}”?',
      Lang.hi => '“${status(s).of(l)}” लिखें?',
      Lang.ta => '“${status(s).of(l)}” என்று எழுதவா?',
    },
  );
  static Msg askPaid(int rupees, Msg how) => Msg.build((l) {
    final money = '${Rupees.format(rupees)} (${how.of(l)})';
    return switch (l) {
      Lang.te => '$money ఇచ్చారని రాయాలా?',
      Lang.en => 'Write down $money as paid?',
      Lang.hi => '$money मिले, लिखें?',
      Lang.ta => '$money கொடுத்ததாக எழுதவா?',
    };
  });
  static const moneySaved = Msg(
    'డబ్బులు రాసుకున్నాను',
    'The payment is saved',
    'पैसे लिख लिए',
    'பணம் எழுதியாச்சு',
  );

  // Delete
  static const deleteOrder = Msg(
    'ఆర్డర్ తీసేయండి',
    'Delete order',
    'ऑर्डर हटाएँ',
    'ஆர்டரை நீக்கு',
  );
  static const deleteOrderQuestion = Msg(
    'ఈ ఆర్డర్ తీసేయాలా? మళ్ళీ తిరిగి రాదు.',
    'Delete this order? It cannot be brought back.',
    'यह ऑर्डर हटाएँ? वापस नहीं आएगा।',
    'இந்த ஆர்டரை நீக்கவா? திரும்ப வராது.',
  );
  static const deleteCustomer = Msg(
    'కస్టమర్‌ని తీసేయండి',
    'Delete customer',
    'ग्राहक हटाएँ',
    'கஸ்டமரை நீக்கு',
  );
  static Msg deleteCustomerQuestion(int orders) => orders == 0
      ? const Msg(
          'ఈ కస్టమర్‌ని తీసేయాలా?',
          'Delete this customer?',
          'यह ग्राहक हटाएँ?',
          'இந்தக் கஸ்டமரை நீக்கவா?',
        )
      : Msg(
          'ఈ కస్టమర్‌ని, వారి $orders ఆర్డర్లను తీసేయాలా? మళ్ళీ తిరిగి రావు.',
          'Delete this customer and their $orders orders? '
              'They cannot be brought back.',
          'यह ग्राहक और इनके $orders ऑर्डर हटाएँ? वापस नहीं आएँगे।',
          'இந்தக் கஸ்டமரையும் $orders ஆர்டர்களையும் நீக்கவா? திரும்ப வராது.',
        );
  static const deletePhotoQuestion = Msg(
    'ఈ ఫోటో తీసేయాలా?',
    'Delete this photo?',
    'यह फ़ोटो हटाएँ?',
    'இந்தப் படத்தை நீக்கவா?',
  );
  static const deletePhoto = Msg(
    'ఫోటో తీసేయండి',
    'Delete photo',
    'फ़ोटो हटाएँ',
    'படத்தை நீக்கு',
  );
  static const deleted = Msg('తీసేశాను', 'Deleted', 'हटा दिया', 'நீக்கியாச்சு');
  static const readyShort = Msg('రెడీ', 'Ready', 'तैयार', 'ரெடி');
  static const showAll = Msg(
    'అన్ని ఆర్డర్లు చూపించు',
    'Show all orders',
    'सारे ऑर्डर दिखाओ',
    'எல்லா ஆர்டர்களும்',
  );
  static const nothingHere = Msg(
    'ఇక్కడ ఏమీ లేవు',
    'Nothing here',
    'यहाँ कुछ नहीं',
    'இங்கே ஒன்றும் இல்லை',
  );
  static const heardLabel = Msg(
    'వినిపించింది',
    'Heard',
    'सुनाई दिया',
    'கேட்டது',
  );

  // Messages for the customer. The person always presses Send.
  static Msg _greet(String name) => Msg(
    'నమస్తే $name గారు,',
    'Namaste $name,',
    'नमस्ते $name जी,',
    'வணக்கம் $name,',
  );
  static Msg _letter(String name, Msg body, String shop) =>
      Msg.build((l) => '${_greet(name).of(l)}\n${body.of(l)}\n– $shop');
  static Msg readyMessage(
    String name,
    Msg garment,
    int? balance,
    String shop, {
    String? upi,
  }) {
    // The ID as text too: it can be copied when the picture cannot be scanned.
    final due = balance == null || balance <= 0
        ? null
        : '${Rupees.format(balance)}${upi == null ? '' : '\nPhonePe / UPI: $upi'}';
    return _letter(
      name,
      Msg(
        'మీ ${garment.te} రెడీ అయింది. వచ్చి తీసుకోండి.'
            '${due == null ? '' : '\nఇవ్వాల్సినది: $due'}',
        'Your ${garment.en} is ready. Please come and collect it.'
            '${due == null ? '' : '\nBalance: $due'}',
        'आपका ${garment.hi} तैयार है। आकर ले जाइए।'
            '${due == null ? '' : '\nबाकी रकम: $due'}',
        'உங்கள் ${garment.ta} ரெடி. வந்து வாங்கிக்கொள்ளுங்கள்.'
            '${due == null ? '' : '\nபாக்கி: $due'}',
      ),
      shop,
    );
  }

  static Msg dateMessage(
    String name,
    Msg garment,
    CalendarDate date,
    String shop, {
    required bool changed,
  }) => _letter(
    name,
    Msg(
      'మీ ${garment.te} ${changed ? 'డెలివరీ తేదీ మారింది. కొత్త తేదీ' : 'డెలివరీ తేదీ'}: '
          '${date.full(Lang.te)}.',
      '${changed ? 'The delivery date of your ${garment.en} has changed to' : 'Your ${garment.en} will be ready on'} '
          '${date.full(Lang.en)}.',
      'आपके ${garment.hi} की ${changed ? 'नई ' : ''}डिलीवरी तारीख: '
          '${date.full(Lang.hi)}.',
      'உங்கள் ${garment.ta} ${changed ? 'புதிய ' : ''}டெலிவரி தேதி: '
          '${date.full(Lang.ta)}.',
    ),
    shop,
  );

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
