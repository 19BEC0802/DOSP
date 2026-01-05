import gleam/dict
import gleam/option.{type Option, Some}
import types.{type DirectMessage, DirectMessage, type EngineState, EngineState}
import utils

pub fn send_message(from_user: String, to_user: String, content: String, reply_to: Option(String), state: EngineState) -> #(String, EngineState) {
  let message_id = utils.generate_id("msg")
  let message = DirectMessage(
    id: message_id,
    from_user: from_user,
    to_user: to_user,
    content: content,
    reply_to: reply_to,
    created_at: utils.get_current_timestamp(),
  )
  let new_messages = dict.insert(state.messages, message_id, message)
  #(message_id, EngineState(..state, messages: new_messages))
}

pub fn reply_to_message(from_user: String, original_message_id: String, content: String, state: EngineState) -> #(String, EngineState) {
  case dict.get(state.messages, original_message_id) {
    Ok(original_message) -> {
      let reply_id = utils.generate_id("reply")
      let reply_message = DirectMessage(
        id: reply_id,
        from_user: from_user,
        to_user: original_message.from_user,
        content: content,
        reply_to: Some(original_message_id),
        created_at: utils.get_current_timestamp(),
      )
      let new_messages = dict.insert(state.messages, reply_id, reply_message)
      #(reply_id, EngineState(..state, messages: new_messages))
    }
    Error(_) -> #("", state)
  }
}

pub fn get_messages_for_user(username: String, state: EngineState) -> List(DirectMessage) {
  dict.fold(state.messages, [], fn(acc, _id, message) {
    case message.to_user == username || message.from_user == username {
      True -> [message, ..acc]
      False -> acc
    }
  })
}