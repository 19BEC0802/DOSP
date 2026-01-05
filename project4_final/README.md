# Author:  
- *Bhargav Reddy Battu [UFID:73447467]*
- *keerthana Chinthala [UFID:85370578]*

# Reddit Clone Simulation Project

This project is a Reddit-like system built using Gleam that allows multiple users to interact through a REST API. Users can create accounts, manage subreddits, post content, vote on posts, comment, and send messages, simulating a real social media environment.

---

## Core Functionality
### Reddit Features
- **User Management**: 
  - Register new users.
  - Retrieve user information.
  - Set user online/offline status.

- **Subreddit Management**: 
  - Create new subreddits.
  - Join or leave subreddits.

- **Posts**: 
  - Create new posts within specific subreddits.
  - Vote on existing posts (upvote/downvote).
  - Add comments to posts.

- **Direct Messaging**: 
  - Send direct messages between users.
  - Retrieve messages for a specific user.

- **User Feeds**: 
  - Get personalized feeds of posts based on the subreddits a user is a member of.

- **Server Statistics**: 
  - Retrieve performance metrics of server activity, such as total requests and active users.


---
## Architecture
The system is structured around a Client-Server architecture with the following components:
- **Client**: 
   - Users interact through HTTP requests, typically using command line tools or applications like Postman.

- **REST API Server**: 
   - Handles incoming requests, performs necessary operations, and communicates with the backend engine to manage data.

- **Engine**: 
   - Maintains the internal state, handling user data, subreddit information, posts, and messages.
---

## Technologies Used
- **Gleam**: A functional programming language that compiles to the Erlang VM, providing a robust framework for building concurrent systems.
- **HTTP Server**: Facilitates web communication for the API.
- **JSON**: Used for data interchange between clients and the API.
---

## Simulation Capabilities
- **Multiple Concurrent Client Processes**: The system supports multiple client instances.
  
- **Realistic User Behavior Patterns**: 
  - **Poster**: Users can create posts within subreddits.
  - **Commenter**: Users can add comments to existing posts, fostering interaction.
  - **Voter**: Users are able to upvote or downvote posts, influencing their visibility.
  - **Lurker**: Users can browse content without interacting, simulating real-world behavior.
  
- **Zipf Distribution for Subreddit Popularity Modeling**: The system models subreddit popularity using the Zipf distribution, allowing realistic engagement patterns that reflect common community behaviors.

- **Online/Offline Connection State Simulation**: The server maintains user connection states, enabling functionality both when users are online and offline.

- **Comprehensive Performance Monitoring and Analytics**: Performance metrics, such as request counts and user activity, are continuously tracked and reported, providing insights into system load and performance.

- **Configurable Activity Levels and Simulation Duration**: Users can alter simulation parameters, including the duration of interactions and the frequency of user activities to optimize testing scenarios.

---

## Prerequisites
- **Gleam**: Make sure to have the **Gleam** runtime and compiler installed. It is essential for running and compiling the Gleam source code.
  
- **OTP**: The system leverages **Erlang's Open Telecommunication Platform (OTP)** for actor-based concurrency, allowing for efficient management of concurrent user processes.

- **CURL**: To interact with the REST API for testing purposes, have **cURL** installed, enabling command-line HTTP requests to the API endpoints.

- **JSON Support**: Ensure that your client tools (like Postman) support JSON to properly format and parse request and response bodies when interacting with the API.

---

## Quick Start


1. **Run the simulation**
   ```
    Run: 
    -	gleam deps download
    -	gleam build
   ```
2. **Run the Server**
  ```
    Run:
    - gleam run -m minimal_server_main
  ```

3. **Running Clients**
  - Open two additional terminal windows (Terminal 2 and Terminal 3) for simulating multiple users.

  a. Create User:
      
      Method: POST 
      EndPoint: /api/users?username=<username>

      Example: curl -X POST "http://localhost:8081/api/users?username=alice"

  b. Get User Info:
      
      Method: GET 
      EndPoint: /api/users/{username}

      Example: curl "http://localhost:8081/api/users/alice"
  
  c. Set User Online Status:
      
      Method: PUT
      Endpoint: /api/users/{username}/status?online=<true|false>

      Example: curl -X PUT "http://localhost:8081/api/users/alice/status?online=false"
  
  d. Create Subreddit
      
      Method: POST
      Endpoint: /api/subreddits?name=<name>&creator=<creator>

      Example: curl -X POST "http://localhost:8081/api/subreddits?name=technology&creator= alice"

  e. Join Subreddit
      
      Method: POST
      Endpoint: /api/subreddits/{name}/join?username=<username>

      Example: curl -X POST "http://localhost:8081/api/subreddits/technology/join?username=bob"

  f. Create Post
      
      Method: POST
      Endpoint: /api/posts?author=<author>&subreddit=<subreddit>&content=<content>
      
      Example: curl -X POST "http://localhost:8081/api/posts?author=alice&subreddit=technology& content=Amazing%20AI%20breakthrough"
  
  g. Vote on Post
      
      Method: POST
      Endpoint: /api/posts/{id}/vote?username=<username>&vote_type=<upvote|downvote>
      
      Example: curl -X POST "http://localhost:8081/api/posts/post_123/vote?username=bob& vote_type=upvote"

  h. Comment Management

      Method: POST
      Endpoint: /api/posts/{id}/comments?author=<author>&content=<content>
      
      Example: curl -X POST "http://localhost:8081/api/posts/post_123/comments?author =bob&content=Great%20post!"

  i. Send Message
      
      Method: POST
      Endpoint: /api/messages?from_user=<from>&to_user=<to>&content=<message>
      
      Example: curl -X POST "http://localhost:8081/api/messages?from_user=bob&to_user= alice&content=Hey%20Alice!"
  j. Get User Feed
      
      Method: GET
      Endpoint: /api/users/{username}/feed
     
      Example: curl "http://localhost:8081/api/users/alice/feed"

  k. Get User Feed
      
      Method: GET
      Endpoint: /api/stats
     
      Example: curl "http://localhost:8081/api/stats"


---

## Configuration Options

The Reddit-like system allows configuration of several options to tailor the user experience and performance characteristics of the application. Below are the key configuration parameters:

- **Server Port**: The port on which the HTTP server runs. Default is `8081`. This can be changed in the `minimal_server_main.gleam` file.
  
- **Max Clients**: Maximum number of simultaneous clients that can interact with the server. The default value is `1000`, but it can be adjusted for performance testing.

- **Subreddit Range**: Adjust the range of subreddits created per simulation based on the number of clients. This modification helps simulate various loads on the server.

---
## Key Performance Highlights

Performance metrics help evaluate system response and user interaction. The following highlights can be monitored:

- **Total Requests**: The total number of requests handled by the server during a session. This indicates the load the server has managed.

- **Active Users**: Number of users currently online, providing insight into user engagement.

- **Response Time**: Average time taken for requests, which is critical for assessing user experience.
Error Rate: Percentage of failed requests, helping identify stability issues in the API.  

---  

## Client Simulators
The system supports client simulations that mimic user behavior in a Reddit-like environment. Users can be created, and actions can be performed programmatically. Below are the key behaviors defined in the client:

- **User Registration**: Each client can register as a unique user.

- **Subreddit Interactions** : Users can join or create subreddits, simulating subreddit management.

- **Post Creation**: Clients generate posts and interact with existing content.

---

## Zipf Distribution

The sequential user interaction, post engagement, and subreddit activities can be governed by a Zipf distribution to model real-world usage patterns. This statistical distribution reflects the common phenomenon whereby a small number of items are immensely popular, while the majority are less sought after.

### Implementation of Zipf Distribution
- **Popularity Rating**: Each subreddit and post can be associated with a popularity score calculated using a Zipf distribution, influencing how often clients interact.

- **Simulation of User Behavior**: Clients will generate activity based on weighted probabilities, allowing for more realistic simulation of user engagement based on their ranking.

---

## Technical Implementation

The technical implementation of the Reddit-like system relies on the following core components:

- **Engine**:
Manages the core data structures, including users, posts, comments, and subreddits.Implements asynchronous message handling for efficient processing.

- **REST API Server**:
Handles incoming HTTP requests and responses.Uses JSON for data interchange, mapped to the structure defined in the types.gleam.

- **Data Models**:
Implemented in types.gleam, where data structures for User, Post, Subreddit, Comment, and DirectMessage are defined.Each data structure contains relevant attributes and methods for manipulation.

- **Request Handling**:
Each endpoint (like creating users, posts, and comments) is handled specifically in the API server logic.
Uses pattern matching to route the requests effectively based on the HTTP method and path.

- **Client Simulation**:
Clients are simulated through the implementation which dynamically interacts with the server's endpoints.


---

## Development Insights

This project exemplifies various advanced concepts in software engineering and distributed systems. Here are the key insights demonstrated by the implementation of Project 4_2:

- **Distributed System Design Principles**:  
  The architecture follows principles of distributed systems, ensuring that the server and engine can operate independently while communicating effectively through defined APIs. This allows scalability and fault tolerance.

- **Actor-Based Concurrent Programming**:  
  The engine utilizes an actor model for handling user interactions and managing state changes. Each user acts as an independent actor that processes messages asynchronously, enabling high concurrency and responsiveness under load.

- **Performance Benchmarking and Analysis**:  
  The system incorporates performance tracking mechanisms that allow for benchmarking various operations, such as user registration, post creation, and data retrieval. Metrics collected during operation include request counts, uptime, and average response times.

- **Simulation of Realistic User Behavior**:  
  Using techniques such as Zipf distribution, the project simulates user interactions and activity patterns to reflect real-world usage scenarios. This approach helps in evaluating the system under conditions that resemble actual user engagement.

- **Scalability Testing Methodologies**:  
  Different configurations and loads can be tested, analyzing how the system scales with an increasing number of users and requests. The architecture supports this through flexible configurations for both the client simulators and the server.

- **Learning Exercise in Distributed Systems and Performance Engineering**:  
  This project serves as both a robust demonstration of a functional Reddit clone and a learning tool for understanding important concepts in distributed systems, concurrent programming, and system performance analysis.
  
  Through these insights, Project 4_2 not only provides a practical application but also enriches the understanding of underlying software engineering principles within a collaborative development environment.
---


