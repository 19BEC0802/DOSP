import gleam/dict
import gleam/list
import gleam/option.{Some, None}
import gleam/int
import types.{type Post, type EngineState}
import user

pub fn get_user_feed(username: String, state: EngineState) -> List(Post) {
  case user.get_user(username, state) {
    Some(user_data) -> {
      let posts = list.fold(user_data.joined_subreddits, [], fn(acc, subreddit_name) {
        case dict.get(state.subreddits, subreddit_name) {
          Ok(subreddit) -> {
            let subreddit_posts = list.fold(subreddit.posts, [], fn(post_acc, post_id) {
              case dict.get(state.posts, post_id) {
                Ok(post) -> [post, ..post_acc]
                Error(_) -> post_acc
              }
            })
            list.append(acc, subreddit_posts)
          }
          Error(_) -> acc
        }
      })
      
      // Sort by score (upvotes - downvotes)
      list.sort(posts, fn(a, b) {
        let score_a = a.upvotes - a.downvotes
        let score_b = b.upvotes - b.downvotes
        int.compare(score_b, score_a)
      })
    }
    None -> []
  }
}