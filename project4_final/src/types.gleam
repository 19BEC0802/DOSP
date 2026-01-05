import gleam/dict.{type Dict}
import gleam/option.{type Option}

// Core data types (unchanged)
pub type User {
  User(
    id: String,
    username: String,
    karma: Int,
    joined_subreddits: List(String),
    created_at: Int,
    is_online: Bool,
  )
}

pub type Subreddit {
  Subreddit(
    name: String,
    members: List(String),
    member_count: Int,
    posts: List(String),
    created_at: Int,
  )
}

pub type Post {
  Post(
    id: String,
    author: String,
    subreddit: String,
    content: String,
    upvotes: Int,
    downvotes: Int,
    comments: List(String),
    created_at: Int,
  )
}

pub type Comment {
  Comment(
    id: String,
    author: String,
    post_id: String,
    parent_id: Option(String),
    content: String,
    upvotes: Int,
    downvotes: Int,
    replies: List(String),
    created_at: Int,
  )
}

pub type DirectMessage {
  DirectMessage(
    id: String,
    from_user: String,
    to_user: String,
    content: String,
    reply_to: Option(String),
    created_at: Int,
  )
}

pub type VoteType {
  Upvote
  Downvote
}

pub type EngineState {
  EngineState(
    users: Dict(String, User),
    subreddits: Dict(String, Subreddit),
    posts: Dict(String, Post),
    comments: Dict(String, Comment),
    messages: Dict(String, DirectMessage),
    user_votes: Dict(String, List(String)),
  )
}

pub type EngineMessage {
  RegisterUser(String)
  CreateSubreddit(String, String)
  JoinSubreddit(String, String)
  LeaveSubreddit(String, String)
  CreatePost(String, String, String)
  AddComment(String, String, String, Option(String))
  VotePost(String, String, VoteType)
  VoteComment(String, String, VoteType)
  SendMessage(String, String, String, Option(String))
  GetFeed(String)
  GetMessages(String)
  GetUser(String)
  SetUserOnline(String, Bool)
  GetPerformanceStats
  GetComprehensiveStats  // Enhanced stats
  Shutdown
  // Enhanced message types
  ReplyToMessage(String, String, String)
  CreateRepost(String, String, String)
  GetCommentReplies(String)
  GetSubredditMembers(String)
}

pub type ClientMessage {
  StartSimulation
  StopSimulation
  JoinRandomSubreddit
  JoinSpecificSubreddit(String)  // For Zipf distribution
  ClientCreatePost
  VoteOnContent
  SendRandomMessage
  GoOffline
  GoOnline
  LeaveRandomSubreddit
  ClientCreateRepost
  ReplyToComment
  CheckFeed
  SendDirectMessage
  SetActivityFrequency(Int)  //For Zipf user behavior
}

// Connection state tracking
pub type ConnectionState {
  Online
  Offline
  Connecting
  Disconnecting
}

//More comprehensive performance metrics
pub type DetailedPerformanceMetrics {
  DetailedPerformanceMetrics(
    total_requests: Int,
    requests_per_second: Float,
    average_response_time: Float,
    active_users: Int,
    peak_concurrent_users: Int,
    concurrent_connections: Int,
    memory_usage: Int,
    uptime: Float,
    total_posts: Int,
    total_comments: Int,
    total_votes: Int,
    total_messages: Int,
    total_subreddits: Int,
    error_count: Int,
    error_rate: Float,
    throughput_rating: String,
    scalability_score: Float,
  )
}

//System health status
pub type SystemHealth {
  Excellent
  Good
  Fair
  Poor
  Critical
}

//Scalability test result
pub type ScalabilityResult {
  ScalabilityResult(
    client_count: Int,
    duration: Int,
    total_actions: Int,
    actions_per_second: Float,
    average_response_time: Float,
    success_rate: Float,
    system_health: SystemHealth,
  )
}