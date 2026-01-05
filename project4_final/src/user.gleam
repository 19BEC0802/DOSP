import gleam/dict
import gleam/list
import gleam/option.{Some, None}
import types.{type User, User, type EngineState, EngineState}
import utils

pub fn create_user(username: String, state: EngineState) -> #(User, EngineState) {
  let user = User(
    id: utils.generate_id("user"),
    username: username,
    karma: 0,
    joined_subreddits: [],
    created_at: utils.get_current_timestamp(),
    is_online: True,
  )
  
  let new_users = dict.insert(state.users, username, user)
  let new_state = EngineState(..state, users: new_users)
  
  #(user, new_state)
}

pub fn get_user(username: String, state: EngineState) -> option.Option(User) {
  case dict.get(state.users, username) {
    Ok(user) -> Some(user)
    Error(_) -> None
  }
}

pub fn update_karma(username: String, points: Int, state: EngineState) -> EngineState {
  case dict.get(state.users, username) {
    Ok(user) -> {
      let updated_user = User(..user, karma: user.karma + points)
      let new_users = dict.insert(state.users, username, updated_user)
      EngineState(..state, users: new_users)
    }
    Error(_) -> state
  }
}

pub fn set_user_online(username: String, online: Bool, state: EngineState) -> EngineState {
  case dict.get(state.users, username) {
    Ok(user) -> {
      let updated_user = User(..user, is_online: online)
      let new_users = dict.insert(state.users, username, updated_user)
      EngineState(..state, users: new_users)
    }
    Error(_) -> state
  }
}

pub fn join_subreddit_user(username: String, subreddit_name: String, state: EngineState) -> EngineState {
  case dict.get(state.users, username) {
    Ok(user) -> {
      let updated_subreddits = [subreddit_name, ..user.joined_subreddits]
      let updated_user = User(..user, joined_subreddits: updated_subreddits)
      let new_users = dict.insert(state.users, username, updated_user)
      EngineState(..state, users: new_users)
    }
    Error(_) -> state
  }
}

pub fn leave_subreddit_user(username: String, subreddit_name: String, state: EngineState) -> EngineState {
  case dict.get(state.users, username) {
    Ok(user) -> {
      let updated_subreddits = list.filter(user.joined_subreddits, fn(sub) { sub != subreddit_name })
      let updated_user = User(..user, joined_subreddits: updated_subreddits)
      let new_users = dict.insert(state.users, username, updated_user)
      EngineState(..state, users: new_users)
    }
    Error(_) -> state
  }
}