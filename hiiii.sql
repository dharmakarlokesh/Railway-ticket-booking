-- DELIMITER $$

-- 
-- -- Procedure: sp_book_ticket
-- 
-- CREATE PROCEDURE sp_book_ticket(
--     IN p_userid INT,
--     IN p_trainid INT,
--     IN p_class VARCHAR(20),
--     IN p_from_station VARCHAR(50),
--     IN p_to_station VARCHAR(50),
--     IN p_passenger_name VARCHAR(100),
--     IN p_email VARCHAR(100),
--     IN p_concession VARCHAR(50)
-- )
-- BEGIN
    
--     -- Local variables for fare calculation and promotion.
    
--     DECLARE seat_available INT DEFAULT 0;
--     DECLARE base_fare DECIMAL(10,2) DEFAULT 0;
--     DECLARE journey_factor DECIMAL(10,2) DEFAULT 1;
--     DECLARE discount_rate DECIMAL(4,2) DEFAULT 0;
--     DECLARE final_amount DECIMAL(10,2);
--     DECLARE pnr_val VARCHAR(30);
    
    
--     -- Variables for confirmed booking seat assignment.
    
--     DECLARE total_capacity INT DEFAULT 0;
--     DECLARE confirmed_capacity INT DEFAULT 0;
--     DECLARE booked_count INT DEFAULT 0;
--     DECLARE coach_capacity INT DEFAULT 0;
--     DECLARE num_coaches INT DEFAULT 0;
--     DECLARE coach_index INT DEFAULT 0;
--     DECLARE coach_assigned VARCHAR(10);
--     DECLARE seat_assigned INT DEFAULT 0;
    
    
--     -- Variables for RAC and Waiting List.
    
--     DECLARE rac_count INT DEFAULT 0;
--     DECLARE wl_count INT DEFAULT 0;
--     DECLARE waiting_no INT DEFAULT 0;  
--     DECLARE rac_seat INT DEFAULT 0;  -- shared RAC seat number
--     DECLARE rac_coach VARCHAR(10);

--     DECLARE rac_capacity_total INT;
    
    
--     -- Constants: coach labels per class.
    
--     -- For confirmed bookings:
--     -- firstclass -> { 'A' }
--     -- 2ac        -> { 'A', 'B' }
--     -- 3ac        -> { 'A', 'B', 'C' }
--     -- sleeper    -> { 'A', 'B', 'C', 'D', 'E' }
    
    
--     -- Generate unique PNR.
--     SET pnr_val = CONCAT('PNR', p_trainid, UNIX_TIMESTAMP());
    
--     -- Set base fare based on class.
--     IF p_class = 'sleeper' THEN
--         SET base_fare = 100;
--         SET num_coaches = 5;
--     ELSEIF p_class = '3ac' THEN
--         SET base_fare = 200;
--         SET num_coaches = 3;
--     ELSEIF p_class = '2ac' THEN
--         SET base_fare = 300;
--         SET num_coaches = 2;
--     ELSEIF p_class = 'firstclass' THEN
--         SET base_fare = 400;
--         SET num_coaches = 1;
--     ELSE
--         SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid class provided';
--     END IF;
    
    
--     -- Apply concession discount.
    
--     SET final_amount = base_fare * journey_factor;
--     IF p_concession = 'student' THEN
--         SET discount_rate = 0.20;
--     ELSEIF p_concession = 'senior citizen' THEN
--         SET discount_rate = 0.40;
--     ELSEIF p_concession = 'disabled' THEN
--         SET discount_rate = 0.60;
--     ELSE
--         SET discount_rate = 0;
--     END IF;
--     SET final_amount = final_amount * (1 - discount_rate);
    
    
--     -- Check seat availability for the confirmed booking.
--     -- Here we assume the seats table holds confirmed available seats (90% of total).
    
--     IF p_class = 'sleeper' THEN
--         SELECT available_sleeper INTO seat_available FROM seats WHERE trainid = p_trainid;
--         SELECT max_sleeper INTO total_capacity FROM trains WHERE trainid = p_trainid;
--     ELSEIF p_class = '3ac' THEN
--         SELECT available_3ac INTO seat_available FROM seats WHERE trainid = p_trainid;
--         SELECT max_3ac INTO total_capacity FROM trains WHERE trainid = p_trainid;
--     ELSEIF p_class = '2ac' THEN
--         SELECT available_2ac INTO seat_available FROM seats WHERE trainid = p_trainid;
--         SELECT max_2ac INTO total_capacity FROM trains WHERE trainid = p_trainid;
--     ELSEIF p_class = 'firstclass' THEN
--         SELECT available_firstclass INTO seat_available FROM seats WHERE trainid = p_trainid;
--         SELECT max_firstclass INTO total_capacity FROM trains WHERE trainid = p_trainid;
--     END IF;
    
--     IF seat_available IS NULL THEN
--         SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Seat availability not found for given train/class';
--     END IF;
    
--     START TRANSACTION;
    
--     IF seat_available > 0 THEN
        
--         -- Confirmed Booking: update seats availability and assign a confirmed seat.
        
--         IF p_class = 'sleeper' THEN
--             UPDATE seats SET available_sleeper = available_sleeper - 1 WHERE trainid = p_trainid;
--         ELSEIF p_class = '3ac' THEN
--             UPDATE seats SET available_3ac = available_3ac - 1 WHERE trainid = p_trainid;
--         ELSEIF p_class = '2ac' THEN
--             UPDATE seats SET available_2ac = available_2ac - 1 WHERE trainid = p_trainid;
--         ELSEIF p_class = 'firstclass' THEN
--             UPDATE seats SET available_firstclass = available_firstclass - 1 WHERE trainid = p_trainid;
--         END IF;
        
        
--         -- Calculate confirmed booking details.
--         -- confirmed_capacity = FLOOR(total_capacity * 0.9)
--         -- booked_count = confirmed_capacity - (remaining confirmed seats)
        
--         SET confirmed_capacity = FLOOR(total_capacity * 0.9);
--         SET booked_count = confirmed_capacity - seat_available + 1; 
--         SET seat_assigned = booked_count; 
        
        
--         -- Compute per-coach confirmed capacity.
        
--         SET coach_capacity = FLOOR(confirmed_capacity / num_coaches);
--         -- Determine which coach this seat falls into.
--         SET coach_index = CEILING(seat_assigned / coach_capacity);
--         CASE coach_index
--             WHEN 1 THEN SET coach_assigned = 'A';
--             WHEN 2 THEN SET coach_assigned = 'B';
--             WHEN 3 THEN SET coach_assigned = 'C';
--             WHEN 4 THEN SET coach_assigned = 'D';
--             WHEN 5 THEN SET coach_assigned = 'E';
--             ELSE SET coach_assigned = 'X';
--         END CASE;
        
        
--         -- Insert confirmed ticket and payment record.
        
--         INSERT INTO tickets 
--             (pnr, userid, trainid, class, from_station, to_station, status, amount, seat_no, coach_no)
--         VALUES 
--             (pnr_val, p_userid, p_trainid, p_class, p_from_station, p_to_station, 'confirmed', final_amount, seat_assigned, coach_assigned);
        
--         INSERT INTO payment 
--             (pnr, userid, trainid, amount, payment_status)
--         VALUES 
--             (pnr_val, p_userid, p_trainid, final_amount, 'Paid');
    
--     ELSE
        
--         -- No confirmed seats available. Check RAC capacity.
--         -- Compute overall RAC capacity for the class.
--         -- For each coach, rac_capacity = FLOOR((total_capacity/num_coaches)*0.1)*2.
        
    
--         SET rac_capacity_total = num_coaches * (FLOOR((total_capacity / num_coaches) * 0.1) * 2);
    
--         SELECT COUNT(*) INTO rac_count 
--           FROM rac 
--          WHERE trainid = p_trainid AND class = p_class;
    
--         IF rac_count < rac_capacity_total THEN
            
--             -- RAC Booking: assign a shared RAC seat.
            
--             SET rac_seat = FLOOR(rac_count / 2) + 1;
--             -- For RAC bookings, assign coach by reusing confirmed coach logic but based on rac_seat.
--             -- (Assuming distribution across coaches similar to confirmed seats)
--             SET coach_capacity = FLOOR((FLOOR(total_capacity * 0.1)) / num_coaches);
--             IF coach_capacity = 0 THEN 
--                 SET coach_capacity = 1; -- fallback in case of very low numbers
--             END IF;
--             SET coach_index = CEILING(rac_seat / coach_capacity);
--             CASE coach_index
--                 WHEN 1 THEN SET rac_coach = 'A';
--                 WHEN 2 THEN SET rac_coach = 'B';
--                 WHEN 3 THEN SET rac_coach = 'C';
--                 WHEN 4 THEN SET rac_coach = 'D';
--                 WHEN 5 THEN SET rac_coach = 'E';
--                 ELSE SET rac_coach = 'X';
--             END CASE;
            
--             INSERT INTO rac 
--                 (pnr, passenger_id, userid, trainid, class, from_station, to_station, status, amount, rac_no, seat_no, coach_no)
--             VALUES 
--                 (pnr_val, NULL, p_userid, p_trainid, p_class, p_from_station, p_to_station, 'active', final_amount, rac_seat, CONCAT('RAC', rac_seat), rac_coach);
--         ELSE
            
--             -- RAC is full; now try waiting list.
            
--             SELECT COUNT(*) INTO wl_count 
--               FROM waiting_list 
--              WHERE trainid = p_trainid AND class = p_class;
    
--             IF wl_count < 20 THEN
--                 SET waiting_no = wl_count + 1;
--                 INSERT INTO waiting_list 
--                     (pnr, passenger_id, userid, trainid, class, from_station, to_station, status, amount, waiting_no)
--                 VALUES 
--                     (pnr_val, NULL, p_userid, p_trainid, p_class, p_from_station, p_to_station, 'active', final_amount, waiting_no);
--             ELSE
--                 ROLLBACK;
--                 SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'No booking available; RAC and Waiting list are full';
--             END IF;
--         END IF;
--     END IF;
    
    
--     -- Insert passenger record.
    
--     INSERT INTO passengers (name, pnr, email, concession_type, trainid)
--     VALUES (p_passenger_name, pnr_val, p_email, p_concession, p_trainid);
    
--     COMMIT;
    
--     SELECT pnr_val AS BookingPNR, final_amount AS Amount;
-- END$$

-- DELIMITER ;

-- --
-- -- Procedure: sp_cancel_ticket
-- --
-- DELIMITER $$
-- CREATE PROCEDURE sp_cancel_ticket(IN p_pnr VARCHAR(30))
-- BEGIN
    
--     -- Variables for cancelled ticket details and promotion.
    
--     DECLARE booked_trainid INT;
--     DECLARE booked_class VARCHAR(20);
--     DECLARE booked_amount DECIMAL(10,2);
--     DECLARE booked_userid INT;
--     DECLARE rec_exists INT DEFAULT 0;
    
--     DECLARE rac_pnr VARCHAR(30);
--     DECLARE rac_userid INT;
--     DECLARE rac_amount DECIMAL(10,2);
--     DECLARE rac_class VARCHAR(20);
    
--     DECLARE wl_pnr VARCHAR(30);
--     DECLARE wl_userid INT;
--     DECLARE wl_amount DECIMAL(10,2);
--     DECLARE wl_class VARCHAR(20);
    
    
--     -- Variables for re-allocation of confirmed seat.
    
--     DECLARE total_capacity INT DEFAULT 0;
--     DECLARE confirmed_capacity INT DEFAULT 0;
--     DECLARE seat_available INT DEFAULT 0;
--     DECLARE booked_count INT DEFAULT 0;
--     DECLARE coach_capacity INT DEFAULT 0;
--     DECLARE num_coaches INT DEFAULT 0;
--     DECLARE coach_index INT DEFAULT 0;
--     DECLARE coach_assigned VARCHAR(10);
--     DECLARE seat_assigned INT DEFAULT 0;
    
    
--     -- Variables for RAC re-allocation.
    
--     DECLARE rac_count INT DEFAULT 0;
--     DECLARE rac_seat INT DEFAULT 0;
--     DECLARE rac_coach VARCHAR(10);
    
--     START TRANSACTION;
    
    
--     -- Check if the PNR belongs to a confirmed ticket.
    
--     SELECT COUNT(*) INTO rec_exists FROM tickets WHERE pnr = p_pnr;
--     IF rec_exists > 0 THEN
--         SELECT trainid, class, amount, userid 
--           INTO booked_trainid, booked_class, booked_amount, booked_userid 
--           FROM tickets WHERE pnr = p_pnr;
--         DELETE FROM tickets WHERE pnr = p_pnr;
        
        
--         -- Restore confirmed seat availability.
        
--         IF booked_class = 'sleeper' THEN
--             UPDATE seats SET available_sleeper = available_sleeper + 1 WHERE trainid = booked_trainid;
--             SELECT max_sleeper INTO total_capacity FROM trains WHERE trainid = booked_trainid;
--             SELECT available_sleeper INTO seat_available FROM seats WHERE trainid = booked_trainid;
--             SET num_coaches = 5;
--         ELSEIF booked_class = '3ac' THEN
--             UPDATE seats SET available_3ac = available_3ac + 1 WHERE trainid = booked_trainid;
--             SELECT max_3ac INTO total_capacity FROM trains WHERE trainid = booked_trainid;
--             SELECT available_3ac INTO seat_available FROM seats WHERE trainid = booked_trainid;
--             SET num_coaches = 3;
--         ELSEIF booked_class = '2ac' THEN
--             UPDATE seats SET available_2ac = available_2ac + 1 WHERE trainid = booked_trainid;
--             SELECT max_2ac INTO total_capacity FROM trains WHERE trainid = booked_trainid;
--             SELECT available_2ac INTO seat_available FROM seats WHERE trainid = booked_trainid;
--             SET num_coaches = 2;
--         ELSEIF booked_class = 'firstclass' THEN
--             UPDATE seats SET available_firstclass = available_firstclass + 1 WHERE trainid = booked_trainid;
--             SELECT max_firstclass INTO total_capacity FROM trains WHERE trainid = booked_trainid;
--             SELECT available_firstclass INTO seat_available FROM seats WHERE trainid = booked_trainid;
--             SET num_coaches = 1;
--         END IF;
        
        
--         -- Insert refund record.
        
--         INSERT INTO refund (pnr, userid, trainid, refund_amount)
--         VALUES (p_pnr, booked_userid, booked_trainid, booked_amount);
        
        
--         -- Promote earliest RAC booking (if exists) for the same train and class.
        
--         SELECT pnr, userid, amount, class 
--           INTO rac_pnr, rac_userid, rac_amount, rac_class
--           FROM rac 
--          WHERE trainid = booked_trainid AND class = booked_class
--          ORDER BY pnr LIMIT 1;
--         IF rac_pnr IS NOT NULL THEN
--             DELETE FROM rac WHERE pnr = rac_pnr;
            
--             -- Allocate confirmed seat for the promoted RAC passenger.
            
--             SET confirmed_capacity = FLOOR(total_capacity * 0.9);
--             SET booked_count = confirmed_capacity - seat_available + 1; 
--             SET seat_assigned = booked_count;
--             SET coach_capacity = FLOOR(confirmed_capacity / num_coaches);
--             SET coach_index = CEILING(seat_assigned / coach_capacity);
--             CASE coach_index
--                 WHEN 1 THEN SET coach_assigned = 'A';
--                 WHEN 2 THEN SET coach_assigned = 'B';
--                 WHEN 3 THEN SET coach_assigned = 'C';
--                 WHEN 4 THEN SET coach_assigned = 'D';
--                 WHEN 5 THEN SET coach_assigned = 'E';
--                 ELSE SET coach_assigned = 'X';
--             END CASE;
            
--             INSERT INTO tickets 
--                 (pnr, userid, trainid, class, from_station, to_station, status, amount, seat_no, coach_no)
--             VALUES 
--                 (rac_pnr, rac_userid, booked_trainid, rac_class, 
--                  (SELECT from_station FROM rac WHERE pnr = rac_pnr),
--                  (SELECT to_station FROM rac WHERE pnr = rac_pnr),
--                  'confirmed', rac_amount, seat_assigned, coach_assigned);
            
--             INSERT INTO payment 
--                 (pnr, userid, trainid, amount, payment_status)
--             VALUES 
--                 (rac_pnr, rac_userid, booked_trainid, rac_amount, 'Paid');
            
            
--             -- Promote earliest waiting list entry (if exists) into RAC.
            
--             SELECT pnr, userid, amount, class 
--               INTO wl_pnr, wl_userid, wl_amount, wl_class
--               FROM waiting_list 
--              WHERE trainid = booked_trainid AND class = booked_class
--              ORDER BY pnr LIMIT 1;
--             IF wl_pnr IS NOT NULL THEN
--                 DELETE FROM waiting_list WHERE pnr = wl_pnr;
                
--                 SELECT COUNT(*) INTO rac_count 
--                   FROM rac 
--                  WHERE trainid = booked_trainid AND class = booked_class;
--                 SET rac_seat = FLOOR(rac_count / 2) + 1;
                
--                 -- Determine coach for promoted RAC booking.
--                 SET coach_capacity = FLOOR((FLOOR(total_capacity * 0.1)) / num_coaches);
--                 IF coach_capacity = 0 THEN SET coach_capacity = 1; END IF;
--                 SET coach_index = CEILING(rac_seat / coach_capacity);
--                 CASE coach_index
--                     WHEN 1 THEN SET rac_coach = 'A';
--                     WHEN 2 THEN SET rac_coach = 'B';
--                     WHEN 3 THEN SET rac_coach = 'C';
--                     WHEN 4 THEN SET rac_coach = 'D';
--                     WHEN 5 THEN SET rac_coach = 'E';
--                     ELSE SET rac_coach = 'X';
--                 END CASE;
                
--                 INSERT INTO rac 
--                     (pnr, passenger_id, userid, trainid, class, from_station, to_station, status, amount, rac_no, seat_no, coach_no)
--                 VALUES 
--                     (wl_pnr, NULL, wl_userid, booked_trainid, wl_class,
--                      (SELECT from_station FROM waiting_list WHERE pnr = wl_pnr),
--                      (SELECT to_station FROM waiting_list WHERE pnr = wl_pnr),
--                      'active', wl_amount, rac_seat, CONCAT('RAC', rac_seat), rac_coach);
--             END IF;
--         END IF;
        
--     ELSE
        
--         -- PNR not found in confirmed tickets; check RAC.
        
--         SELECT COUNT(*) INTO rec_exists FROM rac WHERE pnr = p_pnr;
--         IF rec_exists > 0 THEN
--             SELECT trainid, amount, userid, class
--               INTO booked_trainid, booked_amount, booked_userid, booked_class
--               FROM rac WHERE pnr = p_pnr;
--             DELETE FROM rac WHERE pnr = p_pnr;
            
--             INSERT INTO refund (pnr, userid, trainid, refund_amount)
--             VALUES (p_pnr, booked_userid, booked_trainid, booked_amount);
            
            
--             -- Promote waiting list entry to RAC.
            
--             SELECT pnr, userid, amount, class 
--               INTO wl_pnr, wl_userid, wl_amount, wl_class
--               FROM waiting_list 
--              WHERE trainid = booked_trainid AND class = booked_class
--              ORDER BY pnr LIMIT 1;
--             IF wl_pnr IS NOT NULL THEN
--                 DELETE FROM waiting_list WHERE pnr = wl_pnr;
                
--                 SELECT COUNT(*) INTO rac_count 
--                   FROM rac 
--                  WHERE trainid = booked_trainid AND class = booked_class;
--                 SET rac_seat = FLOOR(rac_count / 2) + 1;
--                 SET coach_capacity = FLOOR((FLOOR(total_capacity * 0.1)) / num_coaches);
--                 IF coach_capacity = 0 THEN SET coach_capacity = 1; END IF;
--                 SET coach_index = CEILING(rac_seat / coach_capacity);
--                 CASE coach_index
--                     WHEN 1 THEN SET rac_coach = 'A';
--                     WHEN 2 THEN SET rac_coach = 'B';
--                     WHEN 3 THEN SET rac_coach = 'C';
--                     WHEN 4 THEN SET rac_coach = 'D';
--                     WHEN 5 THEN SET rac_coach = 'E';
--                     ELSE SET rac_coach = 'X';
--                 END CASE;
                
--                 INSERT INTO rac 
--                     (pnr, passenger_id, userid, trainid, class, from_station, to_station, status, amount, rac_no, seat_no, coach_no)
--                 VALUES 
--                     (wl_pnr, NULL, wl_userid, booked_trainid, wl_class,
--                      (SELECT from_station FROM waiting_list WHERE pnr = wl_pnr),
--                      (SELECT to_station FROM waiting_list WHERE pnr = wl_pnr),
--                      'active', wl_amount, rac_seat, CONCAT('RAC', rac_seat), rac_coach);
--             END IF;
--         ELSE
            
--             -- Finally, check waiting list.
            
--             SELECT COUNT(*) INTO rec_exists FROM waiting_list WHERE pnr = p_pnr;
--             IF rec_exists > 0 THEN
--                 SELECT trainid, amount, userid, class
--                   INTO booked_trainid, booked_amount, booked_userid, booked_class
--                   FROM waiting_list WHERE pnr = p_pnr;
--                 DELETE FROM waiting_list WHERE pnr = p_pnr;
                
--                 INSERT INTO refund (pnr, userid, trainid, refund_amount)
--                 VALUES (p_pnr, booked_userid, booked_trainid, booked_amount);
--             ELSE
--                 SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'PNR not found in any booking category';
--             END IF;
--         END IF;
--     END IF;
    
    
--     -- Remove the passenger record.
    
--     DELETE FROM passengers WHERE pnr = p_pnr;
    
--     COMMIT;
    
--     SELECT 'Cancellation successful' AS Result;
-- END$$
-- DELIMITER ;





DROP TABLE IF EXISTS users;
CREATE TABLE users (
    userid INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(100) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    password VARCHAR(255) NOT NULL,
    role ENUM('user','admin') DEFAULT 'user'
) ENGINE=InnoDB;



DROP TABLE IF EXISTS trains;
CREATE TABLE trains (
    trainid INT PRIMARY KEY AUTO_INCREMENT,
    train_name VARCHAR(100) NOT NULL,
    max_sleeper INT NOT NULL,
    max_3ac INT NOT NULL,
    max_2ac INT NOT NULL,
    max_firstclass INT NOT NULL
) ENGINE=InnoDB;



DROP TABLE IF EXISTS route;
CREATE TABLE route (
    routeid INT PRIMARY KEY AUTO_INCREMENT,
    trainid INT NOT NULL,
    station1 VARCHAR(50) NOT NULL,
    station2 VARCHAR(50) NOT NULL,
    station3 VARCHAR(50) NOT NULL,
    station4 VARCHAR(50) NOT NULL,
    time1 TIME NOT NULL,
    time2 TIME NOT NULL,
    time3 TIME NOT NULL,
    time4 TIME NOT NULL,
    FOREIGN KEY (trainid) REFERENCES trains(trainid)
) ENGINE=InnoDB;


DROP TABLE IF EXISTS seats;
CREATE TABLE seats (
    trainid INT PRIMARY KEY,
    available_sleeper INT NOT NULL,
    available_3ac INT NOT NULL,
    available_2ac INT NOT NULL,
    available_firstclass INT NOT NULL,
    FOREIGN KEY (trainid) REFERENCES trains(trainid)
) ENGINE=InnoDB;


DROP TABLE IF EXISTS seat_class;
CREATE TABLE seat_class (
    class_id INT PRIMARY KEY AUTO_INCREMENT,
    class_name ENUM('sleeper','3ac','2ac','firstclass') UNIQUE NOT NULL
) ENGINE=InnoDB;

INSERT IGNORE INTO seat_class (class_name) VALUES ('sleeper'), ('3ac'), ('2ac'), ('firstclass');




DROP TABLE IF EXISTS passengers;
CREATE TABLE passengers (
    passenger_id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(100) NOT NULL,
    pnr VARCHAR(30) NOT NULL,
    email VARCHAR(100),
    concession_type ENUM('student','senior citizen','disabled','none') DEFAULT 'none',
    trainid INT NOT NULL,
    FOREIGN KEY (trainid) REFERENCES trains(trainid)
) ENGINE=InnoDB;


 

DROP TABLE IF EXISTS schedule;
CREATE TABLE schedule (
    schedule_id INT PRIMARY KEY AUTO_INCREMENT,
    trainid INT NOT NULL,
    station VARCHAR(50) NOT NULL,
    scheduled_time TIME NOT NULL,
    FOREIGN KEY (trainid) REFERENCES trains(trainid)
) ENGINE=InnoDB;




DROP TABLE IF EXISTS tickets;
CREATE TABLE tickets (
    pnr VARCHAR(30) PRIMARY KEY,
    userid INT NOT NULL,
    trainid INT NOT NULL,
    class ENUM('sleeper','3ac','2ac','firstclass') NOT NULL,
    from_station VARCHAR(50),
    to_station VARCHAR(50),
    status ENUM('confirmed','cancelled') DEFAULT 'confirmed',
    amount DECIMAL(10,2) NOT NULL,
    seat_no INT,       
    coach_no VARCHAR(10), 
    FOREIGN KEY (userid) REFERENCES users(userid),
    FOREIGN KEY (trainid) REFERENCES trains(trainid)
) ENGINE=InnoDB;



DROP TABLE IF EXISTS rac;
CREATE TABLE rac (
    pnr VARCHAR(30) PRIMARY KEY,
    userid INT NOT NULL,
    trainid INT NOT NULL,
    class ENUM('sleeper','3ac','2ac','firstclass') NOT NULL,
    from_station VARCHAR(50),
    to_station VARCHAR(50),
    status ENUM('active','cancelled') DEFAULT 'active',
    amount DECIMAL(10,2) NOT NULL,
    rac_no INT, 
    FOREIGN KEY (userid) REFERENCES users(userid),
    FOREIGN KEY (trainid) REFERENCES trains(trainid)
) ENGINE=InnoDB;



DROP TABLE IF EXISTS waiting_list;
CREATE TABLE waiting_list (
    pnr VARCHAR(30) PRIMARY KEY,
    userid INT NOT NULL,
    trainid INT NOT NULL,
    class ENUM('sleeper','3ac','2ac','firstclass') NOT NULL,
    from_station VARCHAR(50),
    to_station VARCHAR(50),
    status ENUM('active','cancelled') DEFAULT 'active',
    amount DECIMAL(10,2) NOT NULL,
    waiting_list_no INT, 
    FOREIGN KEY (userid) REFERENCES users(userid),
    FOREIGN KEY (trainid) REFERENCES trains(trainid)
) ENGINE=InnoDB;




DROP TABLE IF EXISTS refund;
CREATE TABLE refund (
    pnr VARCHAR(30) PRIMARY KEY,
    userid INT NOT NULL,
    trainid INT NOT NULL,
    refund_amount DECIMAL(10,2) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (userid) REFERENCES users(userid),
    FOREIGN KEY (trainid) REFERENCES trains(trainid)
) ENGINE=InnoDB;



DROP TABLE IF EXISTS payment;
CREATE TABLE payment (
    payment_id INT PRIMARY KEY AUTO_INCREMENT,
    pnr VARCHAR(30) NOT NULL,
    userid INT NOT NULL,
    trainid INT NOT NULL,
    amount DECIMAL(10,2) NOT NULL,
    payment_status ENUM('Paid','Refunded') DEFAULT 'Paid',
    payment_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (userid) REFERENCES users(userid),
    FOREIGN KEY (trainid) REFERENCES trains(trainid)
) ENGINE=InnoDB;


DELIMITER $$

-- =======================================
-- Booking Procedure: sp_book_ticket
-- =======================================
CREATE PROCEDURE sp_book_ticket(
    IN p_userid INT,
    IN p_trainid INT,
    IN p_class VARCHAR(20),
    IN p_from_station VARCHAR(50),
    IN p_to_station VARCHAR(50),
    IN p_passenger_name VARCHAR(100),
    IN p_email VARCHAR(100),
    IN p_concession VARCHAR(50)
)
BEGIN
    DECLARE seat_available INT DEFAULT 0;
    DECLARE base_fare DECIMAL(10,2) DEFAULT 0;
    DECLARE journey_factor DECIMAL(10,2) DEFAULT 1;
    DECLARE discount_rate DECIMAL(4,2) DEFAULT 0;
    DECLARE final_amount DECIMAL(10,2);
    DECLARE pnr_val VARCHAR(40);

    DECLARE rac_count INT DEFAULT 0;
    DECLARE wl_count INT DEFAULT 0;
    DECLARE waiting_list_no INT DEFAULT 0;  

    -- Variables for confirmed seat assignment.
    DECLARE capacity INT DEFAULT 0;
    DECLARE new_available INT DEFAULT 0;
    DECLARE seat_assigned INT DEFAULT 0;
    DECLARE coach_assigned VARCHAR(10);

    -- Variable for RAC assignment.
    DECLARE rac_no INT DEFAULT 0;

    -- Maximum allowed RAC passengers per class.
    DECLARE max_rac INT DEFAULT 0;
    
    -- Determine maximum RAC capacity based on class.
    IF p_class = 'firstclass' THEN
        SET max_rac = 6;
    ELSEIF p_class = '2ac' THEN
        SET max_rac = 10;
    ELSEIF p_class = '3ac' THEN
        SET max_rac = 14;
    ELSEIF p_class = 'sleeper' THEN
        SET max_rac = 20;
    ELSE
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid class provided';
    END IF;

    -- Generate unique PNR with additional random digits.
    SET pnr_val = CONCAT('PNR', p_trainid, UNIX_TIMESTAMP(), FLOOR(RAND()*1000));

    -- Determine base fare per class.
    IF p_class = 'sleeper' THEN
        SET base_fare = 100;
    ELSEIF p_class = '3ac' THEN
        SET base_fare = 200;
    ELSEIF p_class = '2ac' THEN
        SET base_fare = 300;
    ELSEIF p_class = 'firstclass' THEN
        SET base_fare = 400;
    END IF;

    -- Calculate amount and apply concession discount.
    SET final_amount = base_fare * journey_factor;
    IF p_concession = 'student' THEN
        SET discount_rate = 0.20;
    ELSEIF p_concession = 'senior citizen' THEN
        SET discount_rate = 0.40;
    ELSEIF p_concession = 'disabled' THEN
        SET discount_rate = 0.60;
    ELSE
        SET discount_rate = 0;
    END IF;
    SET final_amount = final_amount * (1 - discount_rate);

    -- Check confirmed seat availability.
    IF p_class = 'sleeper' THEN
        SELECT available_sleeper INTO seat_available FROM seats WHERE trainid = p_trainid;
    ELSEIF p_class = '3ac' THEN
        SELECT available_3ac INTO seat_available FROM seats WHERE trainid = p_trainid;
    ELSEIF p_class = '2ac' THEN
        SELECT available_2ac INTO seat_available FROM seats WHERE trainid = p_trainid;
    ELSEIF p_class = 'firstclass' THEN
        SELECT available_firstclass INTO seat_available FROM seats WHERE trainid = p_trainid;
    END IF;

    IF seat_available IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Seat availability not found for given train/class';
    END IF;

    START TRANSACTION;
    
    IF seat_available > 0 THEN
        -- Confirmed booking: update seat availability.
        IF p_class = 'sleeper' THEN
            UPDATE seats SET available_sleeper = available_sleeper - 1 WHERE trainid = p_trainid;
            SELECT available_sleeper INTO new_available FROM seats WHERE trainid = p_trainid;
            SELECT max_sleeper INTO capacity FROM trains WHERE trainid = p_trainid;
        ELSEIF p_class = '3ac' THEN
            UPDATE seats SET available_3ac = available_3ac - 1 WHERE trainid = p_trainid;
            SELECT available_3ac INTO new_available FROM seats WHERE trainid = p_trainid;
            SELECT max_3ac INTO capacity FROM trains WHERE trainid = p_trainid;
        ELSEIF p_class = '2ac' THEN
            UPDATE seats SET available_2ac = available_2ac - 1 WHERE trainid = p_trainid;
            SELECT available_2ac INTO new_available FROM seats WHERE trainid = p_trainid;
            SELECT max_2ac INTO capacity FROM trains WHERE trainid = p_trainid;
        ELSEIF p_class = 'firstclass' THEN
            UPDATE seats SET available_firstclass = available_firstclass - 1 WHERE trainid = p_trainid;
            SELECT available_firstclass INTO new_available FROM seats WHERE trainid = p_trainid;
            SELECT max_firstclass INTO capacity FROM trains WHERE trainid = p_trainid;
        END IF;

        IF capacity IS NULL OR new_available IS NULL THEN
            ROLLBACK;
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Could not retrieve seat capacity or availability';
        END IF;

        -- Compute confirmed seat assignment.
        SET seat_assigned = capacity - new_available;
        IF seat_assigned <= 50 THEN
            SET coach_assigned = 'A';
        ELSEIF seat_assigned <= 100 THEN
            SET coach_assigned = 'B';
        ELSEIF seat_assigned <= 150 THEN
            SET coach_assigned = 'C';
        ELSE
            SET coach_assigned = 'D';
        END IF;

        INSERT INTO tickets (pnr, userid, trainid, class, from_station, to_station, status, amount, seat_no, coach_no)
        VALUES (pnr_val, p_userid, p_trainid, p_class, p_from_station, p_to_station, 'confirmed', final_amount, seat_assigned, coach_assigned);

        INSERT INTO payment (pnr, userid, trainid, amount, payment_status)
        VALUES (pnr_val, p_userid, p_trainid, final_amount, 'Paid');
    ELSE
        -- No confirmed seat available: Check RAC for given train and class.
        SELECT COUNT(*) INTO rac_count FROM rac WHERE trainid = p_trainid AND class = p_class;
        IF rac_count < max_rac THEN
            SET rac_no = FLOOR(rac_count / 2) + 1;
            INSERT INTO rac (pnr, userid, trainid, class, from_station, to_station, status, amount, rac_no)
            VALUES (pnr_val, p_userid, p_trainid, p_class, p_from_station, p_to_station, 'active', final_amount, rac_no);
        ELSE
            -- Otherwise, insert into waiting_list.
            SELECT COUNT(*) INTO wl_count FROM waiting_list WHERE trainid = p_trainid AND class = p_class;
            SET waiting_list_no = wl_count + 1;
            INSERT INTO waiting_list (pnr, userid, trainid, class, from_station, to_station, status, amount, waiting_list_no)
            VALUES (pnr_val, p_userid, p_trainid, p_class, p_from_station, p_to_station, 'active', final_amount, waiting_list_no);
        END IF;
    END IF;

    -- Insert passenger record (without seat/coach as per request)
    INSERT INTO passengers (name, pnr, email, concession_type, trainid)
    VALUES (p_passenger_name, pnr_val, p_email, p_concession, p_trainid);

    COMMIT;

    SELECT pnr_val AS BookingPNR, final_amount AS Amount;
END$$

-- =======================================
-- Cancellation Procedure: sp_cancel_ticket
-- =======================================
CREATE PROCEDURE sp_cancel_ticket(
    IN p_pnr VARCHAR(30)
)
BEGIN
    DECLARE booked_trainid INT;
    DECLARE booked_class VARCHAR(20);
    DECLARE booked_amount DECIMAL(10,2);
    DECLARE booked_userid INT;
    
    DECLARE rac_pnr VARCHAR(30);
    DECLARE rac_userid INT;
    DECLARE rac_amount DECIMAL(10,2);
    DECLARE rac_class VARCHAR(20);
    DECLARE rac_from VARCHAR(50);
    DECLARE rac_to VARCHAR(50);
    DECLARE rac_no INT;
    
    DECLARE wl_pnr VARCHAR(30);
    DECLARE wl_userid INT;
    DECLARE wl_amount DECIMAL(10,2);
    DECLARE wl_class VARCHAR(20);
    DECLARE wl_from VARCHAR(50);
    DECLARE wl_to VARCHAR(50);
    DECLARE waiting_list_no INT;
    
    DECLARE new_available INT DEFAULT 0;
    DECLARE capacity INT DEFAULT 0;
    DECLARE seat_assigned INT DEFAULT 0;
    DECLARE coach_assigned VARCHAR(10);
    
    DECLARE rac_count INT DEFAULT 0;
    
    START TRANSACTION;
    
    -- Check if the booking exists as a confirmed ticket.
    IF EXISTS (SELECT 1 FROM tickets WHERE pnr = p_pnr) THEN
        SELECT trainid, class, amount, userid
        INTO booked_trainid, booked_class, booked_amount, booked_userid
        FROM tickets WHERE pnr = p_pnr;
        
        DELETE FROM tickets WHERE pnr = p_pnr;
        
        -- Restore confirmed seat availability.
        IF booked_class = 'sleeper' THEN
            UPDATE seats SET available_sleeper = available_sleeper + 1 WHERE trainid = booked_trainid;
        ELSEIF booked_class = '3ac' THEN
            UPDATE seats SET available_3ac = available_3ac + 1 WHERE trainid = booked_trainid;
        ELSEIF booked_class = '2ac' THEN
            UPDATE seats SET available_2ac = available_2ac + 1 WHERE trainid = booked_trainid;
        ELSEIF booked_class = 'firstclass' THEN
            UPDATE seats SET available_firstclass = available_firstclass + 1 WHERE trainid = booked_trainid;
        END IF;
        
        INSERT INTO refund (pnr, userid, trainid, refund_amount)
        VALUES (p_pnr, booked_userid, booked_trainid, booked_amount);
        
        -- Promote earliest RAC booking for the same train and class.
        IF EXISTS (SELECT 1 FROM rac WHERE trainid = booked_trainid AND class = booked_class ORDER BY pnr LIMIT 1) THEN
            SELECT pnr, userid, amount, class, from_station, to_station, rac_no
            INTO rac_pnr, rac_userid, rac_amount, rac_class, rac_from, rac_to, rac_no
            FROM rac
            WHERE trainid = booked_trainid AND class = booked_class
            ORDER BY pnr LIMIT 1;
            
            DELETE FROM rac WHERE pnr = rac_pnr;
            
            -- Update confirmed seat availability.
            IF booked_class = 'sleeper' THEN
                UPDATE seats SET available_sleeper = available_sleeper - 1 WHERE trainid = booked_trainid;
                SELECT available_sleeper INTO new_available FROM seats WHERE trainid = booked_trainid;
                SELECT max_sleeper INTO capacity FROM trains WHERE trainid = booked_trainid;
            ELSEIF booked_class = '3ac' THEN
                UPDATE seats SET available_3ac = available_3ac - 1 WHERE trainid = booked_trainid;
                SELECT available_3ac INTO new_available FROM seats WHERE trainid = booked_trainid;
                SELECT max_3ac INTO capacity FROM trains WHERE trainid = booked_trainid;
            ELSEIF booked_class = '2ac' THEN
                UPDATE seats SET available_2ac = available_2ac - 1 WHERE trainid = booked_trainid;
                SELECT available_2ac INTO new_available FROM seats WHERE trainid = booked_trainid;
                SELECT max_2ac INTO capacity FROM trains WHERE trainid = booked_trainid;
            ELSEIF booked_class = 'firstclass' THEN
                UPDATE seats SET available_firstclass = available_firstclass - 1 WHERE trainid = booked_trainid;
                SELECT available_firstclass INTO new_available FROM seats WHERE trainid = booked_trainid;
                SELECT max_firstclass INTO capacity FROM trains WHERE trainid = booked_trainid;
            END IF;
            
            SET seat_assigned = capacity - new_available;
            IF seat_assigned <= 50 THEN
                SET coach_assigned = 'A';
            ELSEIF seat_assigned <= 100 THEN
                SET coach_assigned = 'B';
            ELSEIF seat_assigned <= 150 THEN
                SET coach_assigned = 'C';
            ELSE
                SET coach_assigned = 'D';
            END IF;
            
            INSERT INTO tickets (pnr, userid, trainid, class, from_station, to_station, status, amount, seat_no, coach_no)
            VALUES (rac_pnr, rac_userid, booked_trainid, rac_class, rac_from, rac_to, 'confirmed', rac_amount, seat_assigned, coach_assigned);
            
            INSERT INTO payment (pnr, userid, trainid, amount, payment_status)
            VALUES (rac_pnr, rac_userid, booked_trainid, rac_amount, 'Paid');
            
            -- Update seats already done above.
            
            -- Promote earliest waiting list entry into RAC if RAC capacity for that class is not reached.
            SELECT COUNT(*) INTO rac_count FROM rac WHERE trainid = booked_trainid AND class = booked_class;
            IF EXISTS (SELECT 1 FROM waiting_list WHERE trainid = booked_trainid AND class = booked_class ORDER BY pnr LIMIT 1)
            AND rac_count < (CASE 
                                WHEN booked_class = 'firstclass' THEN 6
                                WHEN booked_class = '2ac' THEN 10
                                WHEN booked_class = '3ac' THEN 14
                                WHEN booked_class = 'sleeper' THEN 20
                                ELSE 0
                              END)
            THEN
                SELECT pnr, userid, amount, class, from_station, to_station
                INTO wl_pnr, wl_userid, wl_amount, wl_class, wl_from, wl_to
                FROM waiting_list
                WHERE trainid = booked_trainid AND class = booked_class
                ORDER BY pnr LIMIT 1;
                
                DELETE FROM waiting_list WHERE pnr = wl_pnr;
                
                SET rac_no = FLOOR(rac_count / 2) + 1;
                INSERT INTO rac (pnr, userid, trainid, class, from_station, to_station, status, amount, rac_no)
                VALUES (wl_pnr, wl_userid, booked_trainid, wl_class, wl_from, wl_to, 'active', wl_amount, rac_no);
            END IF;
        END IF;
        
    ELSEIF EXISTS (SELECT 1 FROM rac WHERE pnr = p_pnr) THEN
        SELECT trainid, amount, userid, class
        INTO booked_trainid, booked_amount, booked_userid, booked_class
        FROM rac WHERE pnr = p_pnr;
        
        DELETE FROM rac WHERE pnr = p_pnr;
        
        INSERT INTO refund (pnr, userid, trainid, refund_amount)
        VALUES (p_pnr, booked_userid, booked_trainid, booked_amount);
        
        -- Promote waiting list entry into RAC if available.
        IF EXISTS (SELECT 1 FROM waiting_list WHERE trainid = booked_trainid AND class = booked_class ORDER BY pnr LIMIT 1) THEN
            SELECT pnr, userid, amount, class, from_station, to_station
            INTO wl_pnr, wl_userid, wl_amount, wl_class, wl_from, wl_to
            FROM waiting_list
            WHERE trainid = booked_trainid AND class = booked_class
            ORDER BY pnr LIMIT 1;
            
            DELETE FROM waiting_list WHERE pnr = wl_pnr;
            
            SELECT COUNT(*) INTO rac_count FROM rac WHERE trainid = booked_trainid AND class = booked_class;
            SET rac_no = FLOOR(rac_count / 2) + 1;
            INSERT INTO rac (pnr, userid, trainid, class, from_station, to_station, status, amount, rac_no)
            VALUES (wl_pnr, wl_userid, booked_trainid, wl_class, wl_from, wl_to, 'active', wl_amount, rac_no);
        END IF;
        
    ELSEIF EXISTS (SELECT 1 FROM waiting_list WHERE pnr = p_pnr) THEN
        SELECT trainid, amount, userid, class
        INTO booked_trainid, booked_amount, booked_userid, booked_class
        FROM waiting_list WHERE pnr = p_pnr;
        
        DELETE FROM waiting_list WHERE pnr = p_pnr;
        
        INSERT INTO refund (pnr, userid, trainid, refund_amount)
        VALUES (p_pnr, booked_userid, booked_trainid, booked_amount);
        
    ELSE
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'PNR not found in any booking category';
    END IF;
    
    DELETE FROM passengers WHERE pnr = p_pnr;
    
    COMMIT;
    
    SELECT 'Cancellation successful' AS Result;
END$$

DELIMITER ;