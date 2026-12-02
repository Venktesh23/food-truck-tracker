-- Food Truck Tracker schema. Also run by the app on startup (see app/app.py),
-- so the database is created even if this file is not mounted.
CREATE TABLE IF NOT EXISTS food_trucks (
    id SERIAL PRIMARY KEY,
    name TEXT NOT NULL,
    cuisine TEXT NOT NULL,
    location TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'closed')),
    menu_item TEXT NOT NULL DEFAULT '',
    hours TEXT NOT NULL DEFAULT ''
);

INSERT INTO food_trucks (name, cuisine, location, status, menu_item, hours)
SELECT * FROM (VALUES
  ('Taco Bus', 'Mexican', 'USF Marshall Student Center', 'open', 'Birria Tacos', 'Mon-Fri 11am-2pm'),
  ('The Rolling Pin', 'American', 'Fowler Ave & 50th St', 'open', 'Smash Burger', 'Mon-Sat 11am-8pm'),
  ('Saigon Scooter', 'Vietnamese', 'Tampa Riverwalk', 'closed', 'Banh Mi', 'Tue-Sun 12pm-9pm'),
  ('Sweet Streets', 'Desserts', 'Ybor City', 'open', 'Churro Sundae', 'Daily 1pm-10pm')
) AS s(name, cuisine, location, status, menu_item, hours)
WHERE NOT EXISTS (SELECT 1 FROM food_trucks);
