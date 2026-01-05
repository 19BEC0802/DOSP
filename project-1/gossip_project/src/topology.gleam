import gleam/list

pub fn build_topology(num_nodes: Int, topology_type: String) -> List(List(Int)) {
  case topology_type {
    "full" -> build_full_topology(num_nodes)
    "3D" -> build_3d_topology(num_nodes)
    "line" -> build_line_topology(num_nodes)
    "imp3D" -> build_imperfect_3d_topology(num_nodes)
    _ -> build_full_topology(num_nodes)
  }
}

// REQUIREMENT: Full Network - Every actor connected to every other actor
fn build_full_topology(num_nodes: Int) -> List(List(Int)) {
  list.range(0, num_nodes - 1)
  |> list.map(fn(i) {
    list.range(0, num_nodes - 1)
    |> list.filter(fn(j) { j != i })
  })
}

// REQUIREMENT: Line - Actors in line, 1-2 neighbors each (except endpoints)
fn build_line_topology(num_nodes: Int) -> List(List(Int)) {
  list.range(0, num_nodes - 1)
  |> list.map(fn(i) {
    case i {
      0 -> case num_nodes > 1 {
        True -> [1]
        False -> []
      }
      n if n == num_nodes - 1 -> [num_nodes - 2]
      _ -> [i - 1, i + 1]
    }
  })
}

// REQUIREMENT: 3D Grid - Actors form 3D grid with up to 6 neighbors
fn build_3d_topology(num_nodes: Int) -> List(List(Int)) {
  let cube_size = calculate_cube_size(num_nodes)
  list.range(0, num_nodes - 1)
  |> list.map(fn(index) {
    get_3d_neighbors(index, cube_size, num_nodes)
  })
}

// REQUIREMENT: Imperfect 3D - 3D grid + one additional random neighbor (6+1)
fn build_imperfect_3d_topology(num_nodes: Int) -> List(List(Int)) {
  let base_topology = build_3d_topology(num_nodes)
  list.index_map(base_topology, fn(neighbors, index) {
    let multiplied = index * 7
    let added = multiplied + 13
    let random_neighbor = added % num_nodes
    case list.contains(neighbors, random_neighbor) || random_neighbor == index {
      True -> neighbors
      False -> [random_neighbor, ..neighbors]
    }
  })
}

fn calculate_cube_size(num_nodes: Int) -> Int {
  case num_nodes {
    n if n <= 8 -> 2
    n if n <= 27 -> 3
    n if n <= 64 -> 4
    n if n <= 125 -> 5
    _ -> 6
  }
}

fn get_3d_neighbors(index: Int, cube_size: Int, max_nodes: Int) -> List(Int) {
  let x = index % cube_size
  let temp_div = index / cube_size
  let y = temp_div % cube_size
  let cube_squared = cube_size * cube_size
  let z = index / cube_squared
  
  let potential_neighbors = [
    case x > 0 { True -> [index - 1] False -> [] },
    case x < cube_size - 1 && index + 1 < max_nodes { True -> [index + 1] False -> [] },
    case y > 0 { True -> [index - cube_size] False -> [] },
    case y < cube_size - 1 && index + cube_size < max_nodes { True -> [index + cube_size] False -> [] },
    case z > 0 { True -> [index - cube_squared] False -> [] },
    case z < cube_size - 1 && index + cube_squared < max_nodes { 
      True -> [index + cube_squared] 
      False -> [] 
    }
  ]
  
  potential_neighbors
  |> list.flatten
  |> list.filter(fn(neighbor) { neighbor >= 0 && neighbor < max_nodes })
}