CREATE DATABASE SocialNetworkDB; USE SocialNetworkDB; 
CREATE TABLE users ( 
	user_id INT AUTO_INCREMENT PRIMARY KEY, 
    username VARCHAR(50) NOT NULL UNIQUE, 
    password_hash VARCHAR(255) NOT NULL, 
    email VARCHAR(100) NOT NULL UNIQUE, 
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
); 
CREATE TABLE posts ( 
	post_id INT AUTO_INCREMENT PRIMARY KEY, 
    user_id INT NOT NULL, content TEXT NOT NULL, 
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP, 
    CONSTRAINT fk_posts_user FOREIGN KEY (user_id) REFERENCES users(user_id)
    ON DELETE CASCADE
) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci; 
CREATE TABLE comments ( 
	comment_id INT AUTO_INCREMENT PRIMARY KEY, 
    post_id INT NOT NULL,
    user_id INT NOT NULL, 
    content TEXT NOT NULL, 
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP, 
    CONSTRAINT fk_comments_post FOREIGN KEY (post_id) REFERENCES posts(post_id) ON DELETE CASCADE, 
    CONSTRAINT fk_comments_user FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE 
);
CREATE TABLE friends ( 
	user_id INT NOT NULL, 
    friend_id INT NOT NULL, 
    status ENUM('pending', 'accepted') DEFAULT 'pending', 
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP, PRIMARY KEY(user_id, friend_id), 
    CONSTRAINT chk_no_self_friend CHECK(user_id != friend_id), 
    CONSTRAINT chk_friend_order CHECK(user_id < friend_id), 
    CONSTRAINT fk_friends_user FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE, 
    CONSTRAINT fk_friends_friend FOREIGN KEY (friend_id) REFERENCES users(user_id) ON DELETE CASCADE 
) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci; 
CREATE TABLE likes ( 
	user_id INT NOT NULL, 
    post_id INT NOT NULL, 
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP, 
    PRIMARY KEY(user_id, post_id), 
    CONSTRAINT fk_likes_user FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE, 
    CONSTRAINT fk_likes_post FOREIGN KEY (post_id) REFERENCES posts(post_id) ON DELETE CASCADE 
);
-- Phần 2:
CREATE INDEX idx_post_created_at ON posts(created_at);
CREATE INDEX idx_posts_user_created
ON posts(user_id, created_at DESC);
CREATE INDEX idx_comments_post
ON comments(post_id);
CREATE INDEX idx_comments_user
ON comments(user_id);
CREATE INDEX idx_friends_status
ON friends(status);
CREATE VIEW vw_user_info AS

SELECT
    user_id,
    username,
    email,
    created_at
FROM users;
CREATE VIEW vw_post_statistics AS

SELECT
    p.post_id,

    p.content,

    u.username,

    IFNULL(l.like_count, 0) AS total_likes,

    IFNULL(c.comment_count, 0) AS total_comments

FROM posts p

JOIN users u
ON p.user_id = u.user_id

LEFT JOIN (
    SELECT
        post_id,
        COUNT(*) AS like_count
    FROM likes
    GROUP BY post_id
) l
ON p.post_id = l.post_id

LEFT JOIN (
    SELECT
        post_id,
        COUNT(*) AS comment_count
    FROM comments
    GROUP BY post_id
) c
ON p.post_id = c.post_id;
DELIMITER //

CREATE PROCEDURE sp_register_user(
    IN p_username VARCHAR(50),
    IN p_password_hash VARCHAR(255),
    IN p_email VARCHAR(100)
)
BEGIN

    IF EXISTS (
    SELECT 1
    FROM users
    WHERE email = p_email
)
THEN
    SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT = 'Email đã được sử dụng';
END IF;

    INSERT INTO users(
        username,
        password_hash,
        email
    )
    VALUES(
        p_username,
        p_password_hash,
        p_email
    );

END //
DELIMITER ;

DELIMITER //

CREATE PROCEDURE sp_create_post(
    IN p_user_id INT,
    IN p_content TEXT,
    OUT p_post_id INT
)
BEGIN

    INSERT INTO posts(
        user_id,
        content
    )
    VALUES(
        p_user_id,
        p_content
    );

    SET p_post_id = LAST_INSERT_ID();

END //

DELIMITER ;

DELIMITER //

CREATE PROCEDURE sp_get_friends_paginated(
    IN p_user_id INT,
    IN p_limit INT,
    IN p_offset INT
)
BEGIN

    SELECT
        u.user_id,
        u.username,
        u.email

    FROM friends f

    JOIN users u
    ON (
        CASE
            WHEN f.user_id = p_user_id
            THEN f.friend_id
            ELSE f.user_id
        END
    ) = u.user_id

    WHERE (
        f.user_id = p_user_id
        OR f.friend_id = p_user_id
    )

    AND f.status = 'accepted'

    ORDER BY u.username ASC

    LIMIT p_limit
    OFFSET p_offset;

END //

DELIMITER ;

DELIMITER //

CREATE PROCEDURE sp_like_post(
    IN p_user_id INT,
    IN p_post_id INT
)
BEGIN

    IF EXISTS ( 
		SELECT 1 FROM likes
        WHERE user_id = p_user_id 
        AND post_id = p_post_id ) 
        THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Bạn đã thích bài viết này'; 
        END IF;

    INSERT INTO likes(
        user_id,
        post_id
    )
    VALUES(
        p_user_id,
        p_post_id
    );

END //

DELIMITER ;

DELIMITER //

CREATE PROCEDURE sp_send_friend_request(
    IN p_user_1 INT,
    IN p_user_2 INT
)
BEGIN

    DECLARE v_user_id INT;

    DECLARE v_friend_id INT;

    IF p_user_1 = p_user_2 THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Không thể tự kết bạn';

    END IF;

    IF p_user_1 < p_user_2 THEN

        SET v_user_id = p_user_1;

        SET v_friend_id = p_user_2;

    ELSE

        SET v_user_id = p_user_2;

        SET v_friend_id = p_user_1;

    END IF;

    INSERT INTO friends(
        user_id,
        friend_id,
        status
    )
    VALUES(
        v_user_id,
        v_friend_id,
        'pending'
    );

END //

DELIMITER ;
INSERT INTO users(
    username,
    password_hash,
    email
)
VALUES
('alice', 'hashed_password_1', 'alice@gmail.com'),
('bob', 'hashed_password_2', 'bob@gmail.com'),
('charlie', 'hashed_password_3', 'charlie@gmail.com');

INSERT INTO posts(
    user_id,
    content
)
VALUES
(1, 'Hello everyone'),
(2, 'My first post'),
(3, 'Learning SQL Procedures');

INSERT INTO comments(
    post_id,
    user_id,
    content
)
VALUES
(1, 2, 'Nice post'),
(1, 3, 'Great'),
(2, 1, 'Welcome');

INSERT INTO likes(
    user_id,
    post_id
)
VALUES
(1, 2),
(2, 1),
(3, 1);

INSERT INTO friends(
    user_id,
    friend_id,
    status
)
VALUES
(1, 2, 'accepted'),
(1, 3, 'pending');

CALL sp_register_user(
    'david',
    'hashed_password_4',
    'david@gmail.com'
);

SET @new_post_id = 0;

CALL sp_create_post(
    1,
    'This is a new post',
    @new_post_id
);

SELECT @new_post_id AS new_post_id;

CALL sp_like_post(
    1,
    3
);

CALL sp_get_friends_paginated(
    1,
    10,
    0
);
CALL sp_send_friend_request(
    2,
    3
);
SELECT * FROM vw_user_info;

SELECT * FROM vw_post_statistics;