CREATE TYPE user_role AS ENUM ('passenger', 'driver', 'admin');
	CREATE TYPE driver_status AS ENUM ('online', 'offline', 'busy');
	CREATE TYPE payment_method AS ENUM ('cash', 'card', 'wallet');
	CREATE TYPE payment_status AS ENUM ('pending', 'paid', 'failed');
	CREATE TYPE ride_status AS ENUM ('requested', 'accepted', 'ongoing', 'completed', 'cancelled');
	CREATE TYPE camera_type AS ENUM ('external', 'built_in');
	
	
	CREATE TABLE "User" (
	    id SERIAL PRIMARY KEY,
	    role user_role NOT NULL,
	    name VARCHAR(100) NOT NULL,
	    email VARCHAR(100) UNIQUE NOT NULL,
	    phone VARCHAR(20) UNIQUE NOT NULL,
	    password_hash TEXT NOT NULL,
	    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
	    is_active BOOLEAN DEFAULT TRUE
	);
	
	
	CREATE TABLE DriverProfile (
	    id SERIAL PRIMARY KEY,
	    user_id INT UNIQUE NOT NULL REFERENCES "User"(id) ON DELETE CASCADE,
	    license_number VARCHAR(50) UNIQUE NOT NULL,
	    car_model VARCHAR(100) NOT NULL,
	    car_number VARCHAR(20) NOT NULL,
	    rating NUMERIC(2,1) DEFAULT 5.0 CHECK (rating BETWEEN 0 AND 5),
	    status driver_status DEFAULT 'offline'
	);
	
	
	CREATE TABLE PassengerProfile (
	    id SERIAL PRIMARY KEY,
	    user_id INT UNIQUE NOT NULL REFERENCES "User"(id) ON DELETE CASCADE,
	    preferred_payment_method payment_method DEFAULT 'card',
	    rating NUMERIC(2,1) DEFAULT 5.0 CHECK (rating BETWEEN 0 AND 5),
	    total_rides INT DEFAULT 0 CHECK (total_rides >= 0)
	);
	
	
	CREATE TABLE Ride (
	    id SERIAL PRIMARY KEY,
	    driver_id INT REFERENCES DriverProfile(id) ON DELETE SET NULL,
	    passenger_id INT REFERENCES PassengerProfile(id) ON DELETE SET NULL,
	    pickup_location TEXT NOT NULL,
	    destination_location TEXT NOT NULL,
	    start_time TIMESTAMP,
	    end_time TIMESTAMP,
	    status ride_status DEFAULT 'requested',
	    price NUMERIC(10,2) CHECK (price >= 0)
	);
	
	
	CREATE TABLE Payment (
	    id SERIAL PRIMARY KEY,
	    ride_id INT UNIQUE NOT NULL REFERENCES Ride(id) ON DELETE CASCADE,
	    method payment_method NOT NULL,
	    amount NUMERIC(10,2) CHECK (amount >= 0),
	    status payment_status DEFAULT 'pending',
	    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
	);
	
	
	CREATE TABLE Gesture (
	    id SERIAL PRIMARY KEY,
	    name VARCHAR(100) NOT NULL,
	    description TEXT,
	    command VARCHAR(100) NOT NULL,
	    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
	);
	
	
	CREATE TABLE GestureEvent (
	    id SERIAL PRIMARY KEY,
	    user_id INT NOT NULL REFERENCES "User"(id) ON DELETE CASCADE,
	    gesture_id INT NOT NULL REFERENCES Gesture(id) ON DELETE CASCADE,
	    timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
	    context VARCHAR(100),
	    device_camera camera_type DEFAULT 'built_in'
	);
	
	CREATE TABLE CameraDevice (
	    id SERIAL PRIMARY KEY,
	    user_id INT NOT NULL REFERENCES "User"(id) ON DELETE CASCADE,
	    device_type camera_type DEFAULT 'built_in',
	    resolution VARCHAR(50),
	    status BOOLEAN DEFAULT TRUE,
	    connected_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
	);
	
	CREATE TABLE PromoCode (
	    id SERIAL PRIMARY KEY,
	    code VARCHAR(50) UNIQUE NOT NULL,
	    description TEXT,
	    discount_percent NUMERIC(5,2) CHECK (discount_percent BETWEEN 0 AND 100),
	    valid_from DATE,
	    valid_to DATE,
	    is_active BOOLEAN DEFAULT TRUE
	);
	
	CREATE TABLE UserPromoCode (
	    user_id INT REFERENCES "User"(id) ON DELETE CASCADE,
	    promo_id INT REFERENCES PromoCode(id) ON DELETE CASCADE,
	    used_at TIMESTAMP,
	    PRIMARY KEY (user_id, promo_id)
	);
	
	
	CREATE TABLE SupportTicket (
	    id SERIAL PRIMARY KEY,
	    user_id INT NOT NULL REFERENCES "User"(id) ON DELETE CASCADE,
	    ride_id INT REFERENCES Ride(id) ON DELETE SET NULL,
	    subject VARCHAR(255) NOT NULL,
	    message TEXT NOT NULL,
	    status VARCHAR(50) DEFAULT 'open',
	    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
	);
	
	
	CREATE INDEX idx_driver_status ON DriverProfile(status);
	
	CREATE INDEX idx_payment_status ON Payment(status);
	
	CREATE INDEX idx_promocode_active ON PromoCode(is_active);
	
	CREATE INDEX idx_ticket_status ON SupportTicket(status);
	
	CREATE OR REPLACE VIEW active_drivers_view AS
	SELECT 
	    dp.id AS driver_id,
	    u.name AS driver_name,
	    u.phone AS driver_phone,
	    dp.car_model,
	    dp.car_number,
	    dp.rating,
	    dp.status
	FROM driverprofile dp
	JOIN "User" u ON dp.user_id = u.id
	WHERE dp.status = 'online' AND u.is_active = TRUE;
	
	CREATE OR REPLACE VIEW driver_ratings_summary AS
	SELECT 
	    dp.id AS driver_id,
	    u.name AS driver_name,
	    ROUND(AVG(dp.rating), 2) AS avg_rating,
	    MIN(dp.rating) AS min_rating,
	    MAX(dp.rating) AS max_rating,
	    COUNT(dp.id) AS total_rides
	FROM driverprofile dp
	JOIN "User" u ON dp.user_id = u.id
	JOIN ride r ON r.driver_id = dp.id
	GROUP BY dp.id, u.name;
	
	CREATE OR REPLACE VIEW gesture_events_recent_view AS
	SELECT 
	    ge.id AS event_id,
	    ge.timestamp,
	    g.name AS gesture_name,
	    g.command AS gesture_command,
	    u.id AS user_id,
	    u.name AS user_name,
	    ge.context,
	    ge.device_camera
	FROM gestureevent ge
	JOIN "User" u ON ge.user_id = u.id
	JOIN gesture g ON ge.gesture_id = g.id
	ORDER BY ge.timestamp DESC
	LIMIT 100;
	
	
	CREATE OR REPLACE VIEW promo_usage_summary AS
	SELECT 
	    pc.id AS promo_id,
	    pc.code AS promo_code,
	    pc.discount_percent,
	    COUNT(upc.user_id) AS used_count,
	    pc.is_active,
	    pc.valid_from,
	    pc.valid_to
	FROM promocode pc
	LEFT JOIN userpromocode upc ON upc.promo_id = pc.id
	GROUP BY pc.id, pc.code, pc.discount_percent, pc.is_active, pc.valid_from, pc.valid_to;
	
	CREATE OR REPLACE VIEW support_tickets_overview AS
	SELECT 
	    st.id AS ticket_id,
	    u.name AS user_name,
	    st.subject,
	    st.status,
	    st.created_at
	FROM supportticket st
	JOIN "User" u ON st.user_id = u.id
	ORDER BY st.created_at DESC;
	
	
	CREATE OR REPLACE VIEW driver_efficiency_view AS
	SELECT 
	    dp.id AS driver_id,
	    u.name AS driver_name,
	    COUNT(r.id) AS total_rides,
	    ROUND(AVG(EXTRACT(EPOCH FROM (r.end_time - r.start_time)) / 60), 2) AS avg_duration_minutes,
	    ROUND(AVG(p.amount), 2) AS avg_earnings,
	    ROUND(AVG(dp.rating), 2) AS avg_rating
	FROM driverprofile dp
	JOIN "User" u ON dp.user_id = u.id
	JOIN ride r ON r.driver_id = dp.id
	JOIN payment p ON p.ride_id = r.id
	GROUP BY dp.id, u.name;
