import gleam/dict
import gleam/list
import gleam/option.{Some, None, type Option}
import types.{type Post, Post, type EngineState, EngineState, type VoteType, Upvote, Downvote}
import utils
import user
import subreddit

pub fn create_post(username: String, subreddit_name: String, content: String, state: EngineState) -> #(String, EngineState) {
  let post_id = utils.generate_id("post")
  let post = Post(
    id: post_id,
    author: username,
    subreddit: subreddit_name,
    content: content,
    upvotes: 0,
    downvotes: 0,
    comments: [],
    created_at: utils.get_current_timestamp(),
  )
  
  let new_posts = dict.insert(state.posts, post_id, post)
  let state_with_post = EngineState(..state, posts: new_posts)
  let final_state = subreddit.add_post_to_subreddit(subreddit_name, post_id, state_with_post)
  
  #(post_id, final_state)
}

pub fn create_repost(username: String, original_post_id: String, subreddit_name: String, state: EngineState) -> #(String, EngineState) {
  case dict.get(state.posts, original_post_id) {
    Ok(original_post) -> {
      let repost_id = utils.generate_id("repost")
      let repost = Post(
        id: repost_id,
        author: username,
        subreddit: subreddit_name,
        content: "REPOST: " <> original_post.content <> " (Originally by " <> original_post.author <> ")",
        upvotes: 0,
        downvotes: 0,
        comments: [],
        created_at: utils.get_current_timestamp(),
      )
      
      let new_posts = dict.insert(state.posts, repost_id, repost)
      let state_with_post = EngineState(..state, posts: new_posts)
      let final_state = subreddit.add_post_to_subreddit(subreddit_name, repost_id, state_with_post)
      
      #(repost_id, final_state)
    }
    Error(_) -> #("", state)
  }
}

pub fn vote_on_post(username: String, post_id: String, vote_type: VoteType, state: EngineState) -> EngineState {
  let user_votes = case dict.get(state.user_votes, username) {
    Ok(votes) -> votes
    Error(_) -> []
  }
  
  case list.contains(user_votes, post_id) {
    True -> state
    False -> {
      case dict.get(state.posts, post_id) {
        Ok(post) -> {
          let updated_post = case vote_type {
            Upvote -> Post(..post, upvotes: post.upvotes + 1)
            Downvote -> Post(..post, downvotes: post.downvotes + 1)
          }
          
          let new_posts = dict.insert(state.posts, post_id, updated_post)
          let new_user_votes = dict.insert(state.user_votes, username, [post_id, ..user_votes])
          
          let karma_points = case vote_type {
            Upvote -> 1
            Downvote -> -1
          }
          
          let state_with_votes = EngineState(..state, posts: new_posts, user_votes: new_user_votes)
          user.update_karma(post.author, karma_points, state_with_votes)
        }
        Error(_) -> state
      }
    }
  }
}

pub fn get_post(post_id: String, state: EngineState) -> Option(Post) {
  case dict.get(state.posts, post_id) {
    Ok(post) -> Some(post)
    Error(_) -> None
  }
}