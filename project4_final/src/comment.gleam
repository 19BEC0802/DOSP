import gleam/dict
import gleam/list
import gleam/option.{Some, None, type Option}
import types.{type Comment, Comment, type EngineState, EngineState}
import utils

pub fn get_comment_replies(comment_id: String, state: EngineState) -> List(Comment) {
  case dict.get(state.comments, comment_id) {
    Ok(comment) -> {
      list.fold(comment.replies, [], fn(acc, reply_id) {
        case dict.get(state.comments, reply_id) {
          Ok(reply_comment) -> [reply_comment, ..acc]
          Error(_) -> acc
        }
      })
    }
    Error(_) -> []
  }
}

pub fn add_reply_to_comment(username: String, parent_comment_id: String, content: String, state: EngineState) -> #(String, EngineState) {
  case dict.get(state.comments, parent_comment_id) {
    Ok(parent_comment) -> {
      let reply_id = utils.generate_id("reply")
      let reply_comment = Comment(
        id: reply_id,
        author: username,
        post_id: parent_comment.post_id,
        parent_id: Some(parent_comment_id),
        content: content,
        upvotes: 0,
        downvotes: 0,
        replies: [],
        created_at: utils.get_current_timestamp(),
      )
      
      // Add reply to comments dict
      let new_comments = dict.insert(state.comments, reply_id, reply_comment)
      
      // Update parent comment's replies list
      let updated_parent = Comment(..parent_comment, replies: [reply_id, ..parent_comment.replies])
      let final_comments = dict.insert(new_comments, parent_comment_id, updated_parent)
      
      #(reply_id, EngineState(..state, comments: final_comments))
    }
    Error(_) -> #("", state)
  }
}

pub fn add_comment(username: String, post_id: String, content: String, parent_id: Option(String), state: EngineState) -> #(String, EngineState) {
  let comment_id = utils.generate_id("comment")
  let comment = Comment(
    id: comment_id,
    author: username,
    post_id: post_id,
    parent_id: parent_id,
    content: content,
    upvotes: 0,
    downvotes: 0,
    replies: [],
    created_at: utils.get_current_timestamp(),
  )
  
  let new_comments = dict.insert(state.comments, comment_id, comment)
  let state_with_comment = EngineState(..state, comments: new_comments)
  
  // Add comment to post
  let final_state = case dict.get(state_with_comment.posts, post_id) {
    Ok(post) -> {
      let updated_post = types.Post(..post, comments: [comment_id, ..post.comments])
      let new_posts = dict.insert(state_with_comment.posts, post_id, updated_post)
      EngineState(..state_with_comment, posts: new_posts)
    }
    Error(_) -> state_with_comment
  }
  
  // If replying to a comment, add to parent's replies
  let final_state_with_parent = case parent_id {
    Some(parent_comment_id) -> {
      case dict.get(final_state.comments, parent_comment_id) {
        Ok(parent_comment) -> {
          let updated_parent = Comment(..parent_comment, replies: [comment_id, ..parent_comment.replies])
          let new_comments = dict.insert(final_state.comments, parent_comment_id, updated_parent)
          EngineState(..final_state, comments: new_comments)
        }
        Error(_) -> final_state
      }
    }
    None -> final_state
  }
  
  #(comment_id, final_state_with_parent)
}

pub fn vote_on_comment(username: String, comment_id: String, vote_type: types.VoteType, state: EngineState) -> EngineState {
  let user_votes = case dict.get(state.user_votes, username) {
    Ok(votes) -> votes
    Error(_) -> []
  }
  
  case list.contains(user_votes, comment_id) {
    True -> state // Already voted
    False -> {
      case dict.get(state.comments, comment_id) {
        Ok(comment) -> {
          let updated_comment = case vote_type {
            types.Upvote -> Comment(..comment, upvotes: comment.upvotes + 1)
            types.Downvote -> Comment(..comment, downvotes: comment.downvotes + 1)
          }
          
          let new_comments = dict.insert(state.comments, comment_id, updated_comment)
          let new_user_votes = dict.insert(state.user_votes, username, [comment_id, ..user_votes])
          
          // Update author karma (inline implementation to avoid user module dependency)
          let karma_points = case vote_type {
            types.Upvote -> 1
            types.Downvote -> -1
          }
          
          let state_with_votes = EngineState(..state, comments: new_comments, user_votes: new_user_votes)
          
          // Update user karma inline
          case dict.get(state_with_votes.users, comment.author) {
            Ok(user) -> {
              let updated_user = types.User(..user, karma: user.karma + karma_points)
              let new_users = dict.insert(state_with_votes.users, comment.author, updated_user)
              EngineState(..state_with_votes, users: new_users)
            }
            Error(_) -> state_with_votes
          }
        }
        Error(_) -> state
      }
    }
  }
}