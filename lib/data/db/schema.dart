/// Every table: UUID text id, shop_id, created_at, updated_at (UTC ISO-8601).
/// Dates are 'YYYY-MM-DD'. Measurements are whole eighths of an inch and money
/// is whole rupees; CHECK constraints stop anything else being stored.
/// Version 4 only added words to the dictionary.
const int schemaVersion = 4;

const _common = '''
  id TEXT PRIMARY KEY NOT NULL,
  shop_id TEXT NOT NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL''';

const List<String> schemaV1 = [
  '''
CREATE TABLE shops ($_common,
  name TEXT NOT NULL
)''',
  '''
CREATE TABLE customers ($_common,
  name TEXT NOT NULL,
  name_key TEXT NOT NULL,
  mobile TEXT CHECK (mobile IS NULL OR length(mobile) = 10)
)''',
  'CREATE INDEX idx_customers_name ON customers (shop_id, name_key)',
  'CREATE INDEX idx_customers_mobile ON customers (shop_id, mobile)',
  '''
CREATE TABLE garment_types ($_common,
  code TEXT NOT NULL,
  name_te TEXT NOT NULL,
  name_en TEXT NOT NULL,
  name_hi TEXT NOT NULL,
  name_ta TEXT NOT NULL,
  sort_order INTEGER NOT NULL,
  active INTEGER NOT NULL DEFAULT 1,
  UNIQUE (shop_id, code)
)''',
  '''
CREATE TABLE measurement_fields ($_common,
  garment_type_id TEXT NOT NULL REFERENCES garment_types (id),
  code TEXT NOT NULL,
  name_te TEXT NOT NULL,
  name_en TEXT NOT NULL,
  name_hi TEXT NOT NULL,
  name_ta TEXT NOT NULL,
  min_eighths INTEGER NOT NULL CHECK (typeof(min_eighths) = 'integer'),
  max_eighths INTEGER NOT NULL CHECK (typeof(max_eighths) = 'integer'),
  sort_order INTEGER NOT NULL,
  active INTEGER NOT NULL DEFAULT 1,
  UNIQUE (garment_type_id, code),
  CHECK (min_eighths > 0 AND min_eighths <= max_eighths)
)''',
  '''
CREATE TABLE dictionary_words ($_common,
  kind TEXT NOT NULL CHECK (kind IN ('field', 'garment')),
  target TEXT NOT NULL,
  spoken TEXT NOT NULL,
  spoken_key TEXT NOT NULL,
  verified INTEGER NOT NULL DEFAULT 0,
  UNIQUE (shop_id, kind, spoken_key)
)''',
  '''
CREATE TABLE orders ($_common,
  customer_id TEXT NOT NULL REFERENCES customers (id),
  garment_type_id TEXT NOT NULL REFERENCES garment_types (id),
  status TEXT NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'stitching', 'ready', 'delivered')),
  delivery_date TEXT NOT NULL CHECK (length(delivery_date) = 10),
  design_note TEXT,
  price_rupees INTEGER
    CHECK (price_rupees IS NULL OR
      (typeof(price_rupees) = 'integer' AND price_rupees >= 0))
)''',
  'CREATE INDEX idx_orders_delivery ON orders (shop_id, delivery_date)',
  'CREATE INDEX idx_orders_customer ON orders (customer_id)',
  '''
CREATE TABLE order_measurements ($_common,
  order_id TEXT NOT NULL REFERENCES orders (id) ON DELETE CASCADE,
  field_id TEXT NOT NULL REFERENCES measurement_fields (id),
  value_eighths INTEGER NOT NULL
    CHECK (typeof(value_eighths) = 'integer' AND value_eighths > 0),
  source TEXT NOT NULL CHECK (source IN ('voice', 'touch')),
  range_confirmed INTEGER NOT NULL DEFAULT 0,
  UNIQUE (order_id, field_id)
)''',
  '''
CREATE TABLE order_transcripts ($_common,
  order_id TEXT NOT NULL REFERENCES orders (id) ON DELETE CASCADE,
  step TEXT NOT NULL,
  heard_text TEXT NOT NULL,
  other_guesses TEXT NOT NULL DEFAULT '[]',
  heard_at TEXT NOT NULL
)''',
  'CREATE INDEX idx_transcripts_order ON order_transcripts (order_id)',
  '''
CREATE TABLE order_photos ($_common,
  order_id TEXT NOT NULL REFERENCES orders (id) ON DELETE CASCADE,
  kind TEXT NOT NULL CHECK (kind IN ('cloth', 'design', 'slip')),
  file_name TEXT NOT NULL
)''',
  'CREATE INDEX idx_photos_order ON order_photos (order_id)',
  '''
CREATE TABLE payments ($_common,
  order_id TEXT NOT NULL REFERENCES orders (id) ON DELETE CASCADE,
  kind TEXT NOT NULL CHECK (kind IN ('advance', 'balance')),
  amount_rupees INTEGER NOT NULL
    CHECK (typeof(amount_rupees) = 'integer' AND amount_rupees > 0),
  method TEXT CHECK (method IS NULL OR method IN ('cash', 'upi')),
  paid_on TEXT NOT NULL
)''',
  'CREATE INDEX idx_payments_order ON payments (order_id)',
  '''
CREATE TABLE delivery_date_history ($_common,
  order_id TEXT NOT NULL REFERENCES orders (id) ON DELETE CASCADE,
  old_date TEXT,
  new_date TEXT NOT NULL
)''',
  'CREATE INDEX idx_date_history_order ON delivery_date_history (order_id)',
  '''
CREATE TABLE settings ($_common,
  key TEXT NOT NULL,
  value TEXT NOT NULL,
  UNIQUE (shop_id, key)
)''',
];

/// Version 2: design catalogue, and the shapes chosen for the garment drawing.
/// Phones that already have version 1 get exactly these steps and keep
/// everything they have.
const List<String> schemaV2 = [
  '''
CREATE TABLE designs ($_common,
  garment_type_id TEXT NOT NULL REFERENCES garment_types (id),
  name TEXT NOT NULL,
  price_rupees INTEGER
    CHECK (price_rupees IS NULL OR
      (typeof(price_rupees) = 'integer' AND price_rupees >= 0)),
  file_name TEXT
)''',
  'ALTER TABLE orders ADD COLUMN design_id TEXT '
      'REFERENCES designs (id) ON DELETE SET NULL',
  'ALTER TABLE orders ADD COLUMN neck_front TEXT',
  'ALTER TABLE orders ADD COLUMN neck_back TEXT',
  'ALTER TABLE orders ADD COLUMN sleeve TEXT',
  'CREATE INDEX idx_orders_status ON orders (shop_id, status, delivery_date)',
];

/// Version 3: the style is part of the order ("రౌండ్ నెక్ బ్లౌజ్"), and words
/// can also be learned for styles and numbers. SQLite cannot change a CHECK, so
/// the word list is copied into a new table.
const List<String> schemaV3 = [
  'ALTER TABLE orders ADD COLUMN style_name TEXT',
  '''
CREATE TABLE dictionary_words_new ($_common,
  kind TEXT NOT NULL CHECK (kind IN ('field', 'garment', 'style', 'number')),
  target TEXT NOT NULL,
  spoken TEXT NOT NULL,
  spoken_key TEXT NOT NULL,
  verified INTEGER NOT NULL DEFAULT 0,
  UNIQUE (shop_id, kind, spoken_key)
)''',
  'INSERT INTO dictionary_words_new (id, shop_id, created_at, updated_at, '
      'kind, target, spoken, spoken_key, verified) '
      'SELECT id, shop_id, created_at, updated_at, '
      'kind, target, spoken, spoken_key, verified '
      'FROM dictionary_words ORDER BY rowid',
  'DROP TABLE dictionary_words',
  'ALTER TABLE dictionary_words_new RENAME TO dictionary_words',
];

/// Every table that holds shop data, parents before children. A backup copies
/// exactly these.
const List<String> allTables = [
  'shops',
  'customers',
  'garment_types',
  'measurement_fields',
  'dictionary_words',
  'designs',
  'orders',
  'order_measurements',
  'order_transcripts',
  'order_photos',
  'payments',
  'delivery_date_history',
  'settings',
];
