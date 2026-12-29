-- Every push and every dispatch looks a user's phones up by user.
CREATE INDEX device_tokens_user_id_idx ON device_tokens (user_id);
