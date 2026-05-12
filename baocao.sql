CREATE DATABASE ss15_social_network_db;
USE ss15_social_network_db;

-- 1. TABLE USERS

CREATE TABLE users (
    user_id INT PRIMARY KEY AUTO_INCREMENT,
    username VARCHAR(50) NOT NULL UNIQUE,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);


-- 2. TABLE POSTS

CREATE TABLE posts (
    post_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    content TEXT NOT NULL,

    like_count INT DEFAULT 0,
    comment_count INT DEFAULT 0,

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_posts_users
    FOREIGN KEY (user_id)
    REFERENCES users(user_id)
);

-- FULLTEXT SEARCH

ALTER TABLE posts
ADD FULLTEXT(content);

-- 3. TABLE COMMENTS

CREATE TABLE comments (
    comment_id INT PRIMARY KEY AUTO_INCREMENT,
    post_id INT NOT NULL,
    user_id INT NOT NULL,
    content TEXT NOT NULL,

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_comments_posts
    FOREIGN KEY (post_id)
    REFERENCES posts(post_id),

    CONSTRAINT fk_comments_users
    FOREIGN KEY (user_id)
    REFERENCES users(user_id)
);


-- 4. TABLE LIKES

CREATE TABLE likes (
    like_id INT PRIMARY KEY AUTO_INCREMENT,

    user_id INT NOT NULL,
    post_id INT NOT NULL,

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT uq_user_post
    UNIQUE(user_id, post_id),

    CONSTRAINT fk_likes_users
    FOREIGN KEY (user_id)
    REFERENCES users(user_id),

    CONSTRAINT fk_likes_posts
    FOREIGN KEY (post_id)
    REFERENCES posts(post_id)
);


-- 5. TABLE FRIENDS

CREATE TABLE friends (
    friendship_id INT PRIMARY KEY AUTO_INCREMENT,

    user_id INT NOT NULL,
    friend_id INT NOT NULL,

    status VARCHAR(20)
    CHECK(status IN ('pending', 'accepted')),

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT chk_not_self_friend
    CHECK(user_id <> friend_id),

    CONSTRAINT fk_friends_user
    FOREIGN KEY (user_id)
    REFERENCES users(user_id),

    CONSTRAINT fk_friends_friend
    FOREIGN KEY (friend_id)
    REFERENCES users(user_id)
);


-- 6. TABLE POST LOGS

CREATE TABLE post_logs (
    log_id INT PRIMARY KEY AUTO_INCREMENT,
    post_id INT,
    post_content TEXT,
    deleted_at DATETIME DEFAULT CURRENT_TIMESTAMP
);


INSERT INTO users(username, password, email)
VALUES
('alice', '123456', 'alice@gmail.com'),
('bob', '123456', 'bob@gmail.com'),
('charlie', '123456', 'charlie@gmail.com');


INSERT INTO posts(user_id, content)
VALUES
(1, 'Hello everyone'),
(2, 'Learning MySQL'),
(3, 'Social network project');


INSERT INTO comments(post_id, user_id, content)
VALUES
(1, 2, 'Nice post'),
(1, 3, 'Very good');


INSERT INTO likes(user_id, post_id)
VALUES
(1, 2),
(2, 1),
(3, 1);

INSERT INTO friends(user_id, friend_id, status)
VALUES
(1, 2, 'accepted'),
(1, 3, 'pending');


-- Câu 1:
CREATE VIEW view_user_info 
AS 
SELECT user_id , username , email , created_at 
FROM users ;


SELECT * FROM view_user_info;



-- Câu 2: 

DELIMITER //

CREATE PROCEDURE sp_add_user ( IN p_username VARCHAR(50) , IN p_password VARCHAR(255) , IN p_email VARCHAR(100) )

BEGIN 

	declare check_username int;
    declare check_email int;
    
    select count(*) into check_username
    from users
    where username = p_username;
    
    if check_username > 0 then
		signal sqlstate '45000'
        set message_text = 'Lỗi';
	else 
		select count(*) into check_email from users where email = p_email;
        if check_email > 0 then
			signal sqlstate '45000'
            set message_text = 'Loi';
		else
			insert into users(username , password , email)
            values (p_username , p_password , p_email );
		end if;
	end if;
    
END //

DELIMTER ;


-- Câu 3: 


DELIMITER //

CREATE TRIGGER tg_after_like_insert
AFTER INSERT ON likes
FOR EACH ROW
BEGIN

    UPDATE posts
    SET like_count = like_count + 1
    WHERE post_id = NEW.post_id;

END //

DELIMITER ;

insert into likes( user_id , post_id )
values (1 , 3);

-- 2. LIKE DELETE

DELIMITER //

CREATE TRIGGER tg_after_like_delete
AFTER DELETE ON likes
FOR EACH ROW
BEGIN

    UPDATE posts
    SET like_count =
        CASE
            WHEN like_count > 0 THEN like_count - 1
            ELSE 0
        END
    WHERE post_id = OLD.post_id;

END //

DELIMITER ;


-- 3. COMMENT INSERT

DELIMITER //

CREATE TRIGGER tg_after_comment_insert
AFTER INSERT ON comments
FOR EACH ROW
BEGIN

    UPDATE posts
    SET comment_count = comment_count + 1
    WHERE post_id = NEW.post_id;

END //

DELIMITER ;


-- 4. COMMENT DELETE

DELIMITER //

CREATE TRIGGER tg_after_comment_delete
AFTER DELETE ON comments
FOR EACH ROW
BEGIN

    UPDATE posts
    SET comment_count =
        CASE
            WHEN comment_count > 0 THEN comment_count - 1
            ELSE 0
        END
    WHERE post_id = OLD.post_id;

END //

DELIMITER ;


-- Câu 4:


DELIMITER //

CREATE PROCEDURE sp_user_activity_report()
BEGIN

    SELECT 
        u.user_id,
        u.username,
        COUNT(DISTINCT p.post_id) AS total_posts,
        COUNT(DISTINCT l.like_id) AS total_likes,
        COUNT(DISTINCT c.comment_id) AS total_comments
    FROM users u
    LEFT JOIN posts p
        ON u.user_id = p.user_id
    LEFT JOIN likes l
        ON u.user_id = l.user_id
    LEFT JOIN comments c
        ON u.user_id = c.user_id
    GROUP BY u.user_id, u.username;

END //

DELIMITER ;


CALL sp_user_activity_report();



-- Câu 5: 



DELIMITER //

CREATE PROCEDURE beforedeleteuser(
	IN p_user_id int
)
BEGIN 
	declare v_count int ;
	declare exit handler for sqlexception
    begin 
		rollback;
        resignal;
	end ;
    
	start transaction;
    
	select 
    count(*) into v_count 
    from users 
    where user_id = p_user_id ;
    
    if v_count = 0 then 
    signal sqlstate '45000' 
    set message_text = 'Lỗi: người dùng không tồn tại';
    end if;
    
	delete from friends 
    where user_id = p_user_id or friend_id = p_user_id;
    
    delete from likes
    where post_id in (
		select post_id 
        from posts
        where user_id = p_user_id
    );
    
    delete from comments 
    where post_id in (
		select post_id 
        from posts
        where user_id = p_user_id
    );
    
    delete from posts
    where user_id = p_user_id;
    
    delete from users 
    where user_id = p_user_id;
    
    commit;

END//

DELIMITER ;

-- test case 
CALL beforedeleteuser (4);



-- Câu 6:


DELIMITER //

CREATE TRIGGER tg_before_friend_insert 

before insert on friends 

for each row 

BEGIN 
	declare v_count int ;
    select 
    count(*) into v_count
    from friends
    where user_id = new.user_id and friend_id = new.friend_id ;
    
	if new.user_id = new.friend_id then 
		signal sqlstate '45000' 
		set message_text = 'Lỗi: không thể tự kết bạn với chính mình';
    elseif v_count > 0 then 
        signal sqlstate '45000' 
        set message_text = 'Lỗi: Cặp bạn bè này đã tồn tại';
        
	elseif exists (
			select 1 
            from friends 
            where user_id = new.friend_id and friend_id = new.user_id 
        ) then signal sqlstate '45000' 
        set message_text = 'Lỗi : Không thể gửi ngược lại lời mời kết bạn';
        end if;
        
        if new.status is null then 
        set new.status = 'pending';
        end if;
END //

DELIMITER ;


insert into friends (user_id,friend_id)
values (1,4) ;


insert into friends (user_id,friend_id)
values (1,1);


insert into friends (user_id,friend_id)
values (1,5);







