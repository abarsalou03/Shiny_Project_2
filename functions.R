library(tidyverse)
library(stringr)
library(purrr)
library(tidyr)

# Helper functions
`%||%` <- function(a, b) if (is.null(a) || length(a) == 0) b else a

first_or_na <- function(x) {
  if (length(x) == 0 || is.na(x[1])) NA_character_ else x[1]
}

safe_extract_ids <- function(lines, pattern) {
  if (length(lines) == 0) return(character(0))
  out <- str_extract_all(lines, pattern)
  if (length(out) == 0) return(character(0))
  unlist(out, use.names = FALSE) %>% discard(is.na)
}

split_ids <- function(x) {
  if (length(x) == 0 || is.na(x[1]) || x[1] == "") return(character(0))
  str_split(x[1], ",")[[1]] %>% str_trim()
}

get_year <- function(date_raw) {
  if (is.na(date_raw) || date_raw == "") return(NA_integer_)
  y <- str_extract(date_raw, "[0-9]{4}$")
  if (is.na(y)) NA_integer_ else as.integer(y)
}

# GEDCOM parsing 
read_gedcom_tidy <- function(path) {
  x <- readLines(path, warn = FALSE)
  
  rec_starts <- which(str_detect(x, "^0 "))
  rec_ends   <- c(rec_starts[-1] - 1, length(x))
  blocks     <- map2(rec_starts, rec_ends, ~ x[.x:.y])
  
  parse_indi <- function(b) {
    id <- str_extract(b[1], "@I[0-9]+@")
    
    name_line <- b[str_detect(b, "^1 NAME ")]
    sex_line  <- b[str_detect(b, "^1 SEX ")]
    
    name <- if (length(name_line) > 0) str_remove(name_line[1], "^1 NAME ") else NA_character_
    sex  <- if (length(sex_line)  > 0) str_remove(sex_line[1],  "^1 SEX ")  else NA_character_
    
    birt_idx  <- which(str_detect(b, "^1 BIRT"))[1]
    birt_date <- NA_character_
    birt_plac <- NA_character_
    
    if (!is.na(birt_idx)) {
      sub <- b[(birt_idx + 1):min(length(b), birt_idx + 6)]
      date_line <- sub[str_detect(sub, "^2 DATE ")]
      plac_line <- sub[str_detect(sub, "^2 PLAC ")]
      if (length(date_line) > 0) birt_date <- str_remove(date_line[1], "^2 DATE ")
      if (length(plac_line) > 0) birt_plac <- str_remove(plac_line[1], "^2 PLAC ")
    }
    
    famc <- safe_extract_ids(b[str_detect(b, "^1 FAMC ")], "@F[0-9]+@")
    fams <- safe_extract_ids(b[str_detect(b, "^1 FAMS ")], "@F[0-9]+@")
    
    tibble(
      id = id,
      name = name,
      sex = sex,
      birth_date_raw = birt_date,
      birth_place = birt_plac,
      famc = if (length(famc) == 0) NA_character_ else paste(famc, collapse = ","),
      fams = if (length(fams) == 0) NA_character_ else paste(fams, collapse = ",")
    )
  }
  
  parse_fam <- function(b) {
    fid <- str_extract(b[1], "@F[0-9]+@")
    
    husb_line  <- b[str_detect(b, "^1 HUSB ")]
    wife_line  <- b[str_detect(b, "^1 WIFE ")]
    chil_lines <- b[str_detect(b, "^1 CHIL ")]
    
    husb <- if (length(husb_line) > 0) str_extract(husb_line[1], "@I[0-9]+@") else NA_character_
    wife <- if (length(wife_line) > 0) str_extract(wife_line[1], "@I[0-9]+@") else NA_character_
    chil <- safe_extract_ids(chil_lines, "@I[0-9]+@")
    
    marr_idx  <- which(str_detect(b, "^1 MARR"))[1]
    marr_date <- NA_character_
    if (!is.na(marr_idx)) {
      sub <- b[(marr_idx + 1):min(length(b), marr_idx + 4)]
      date_line <- sub[str_detect(sub, "^2 DATE ")]
      if (length(date_line) > 0) marr_date <- str_remove(date_line[1], "^2 DATE ")
    }
    
    tibble(
      fam_id = fid,
      husb = husb,
      wife = wife,
      marr_date_raw = marr_date,
      children = if (length(chil) == 0) NA_character_ else paste(chil, collapse = ",")
    )
  }
  
  indi_blocks <- blocks[map_lgl(blocks, ~ str_detect(.x[1], " INDI$"))]
  fam_blocks  <- blocks[map_lgl(blocks, ~ str_detect(.x[1], " FAM$"))]
  
  list(
    individuals = map_dfr(indi_blocks, parse_indi),
    families    = map_dfr(fam_blocks,  parse_fam)
  )
}

# Family relationships
get_parents <- function(ind_id, individuals, families) {
  famc   <- individuals %>% filter(id == ind_id) %>% pull(famc)
  fam_id <- split_ids(famc)[1]
  if (is.na(fam_id) || fam_id == "") return(list(father = NA_character_, mother = NA_character_))
  
  fam <- families %>% filter(fam_id == fam_id)
  list(
    father = first_or_na(fam$husb),
    mother = first_or_na(fam$wife)
  )
}

get_ancestor_ids <- function(root_id, generations, branch, individuals, families) {
  keep <- c(root_id)
  
  if (branch == "all") {
    current <- root_id
    for (g in seq_len(generations)) {
      parents <- map(current, ~ get_parents(.x, individuals, families))
      next_ids <- parents %>%
        map(~ c(.x$father, .x$mother)) %>%
        unlist() %>%
        unique() %>%
        discard(is.na)
      
      if (length(next_ids) == 0) break
      keep <- unique(c(keep, next_ids))
      current <- next_ids
    }
    return(keep)
  }
  
  current <- root_id
  for (g in seq_len(generations)) {
    p <- get_parents(current, individuals, families)
    next_id <- if (branch == "paternal") p$father else p$mother
    if (is.na(next_id)) break
    keep <- unique(c(keep, next_id))
    current <- next_id
  }
  
  keep
}

# Pedigree graph
build_pedigree_edges <- function(sub_individuals, individuals, families) {
  map_dfr(sub_individuals$id, function(cid) {
    p <- get_parents(cid, individuals, families)
    tibble(child = cid, father = p$father, mother = p$mother)
  }) %>%
    pivot_longer(cols = c(father, mother), values_to = "parent") %>%
    filter(!is.na(parent)) %>%
    filter(parent %in% sub_individuals$id, child %in% sub_individuals$id) %>%
    transmute(from = parent, to = child) %>%
    distinct() %>%
    filter(from != to)
}

build_dot_pedigree <- function(node_tbl, ped_edges) {
  node_lines <- paste0('"', node_tbl$id, '" [label="', gsub('"', "", node_tbl$label), '"];')
  edge_lines <- paste0('"', ped_edges$from, '" -> "', ped_edges$to, '";')
  
  paste0(
    "digraph pedigree {\n",
    "  graph [layout=dot, rankdir=TB];\n",
    "  node [shape=box];\n",
    "  ", paste(node_lines, collapse = "\n  "), "\n",
    "  ", paste(edge_lines, collapse = "\n  "), "\n",
    "}\n"
  )
}

# Relationship path
make_adjacency <- function(edge_df) {
  nodes <- unique(c(edge_df$from, edge_df$to))
  adj <- setNames(vector("list", length(nodes)), nodes)
  
  for (i in seq_len(nrow(edge_df))) {
    a <- edge_df$from[i]
    b <- edge_df$to[i]
    if (!is.na(a) && !is.na(b) && a != "" && b != "" && a != b) {
      adj[[a]] <- unique(c(adj[[a]], b))
      adj[[b]] <- unique(c(adj[[b]], a))
    }
  }
  adj
}

bfs_path <- function(start, goal, adj) {
  if (is.na(start) || is.na(goal) || start == "" || goal == "") return(character(0))
  if (!(start %in% names(adj)) || !(goal %in% names(adj))) return(character(0))
  if (start == goal) return(c(start))
  
  q <- start
  visited <- setNames(rep(FALSE, length(adj)), names(adj))
  visited[start] <- TRUE
  parent <- setNames(rep(NA_character_, length(adj)), names(adj))
  
  while (length(q) > 0) {
    v <- q[1]
    q <- q[-1]
    
    for (nxt in adj[[v]]) {
      if (!visited[[nxt]]) {
        visited[[nxt]] <- TRUE
        parent[[nxt]] <- v
        
        if (nxt == goal) {
          path <- goal
          cur <- goal
          while (!is.na(parent[[cur]])) {
            cur <- parent[[cur]]
            path <- c(cur, path)
          }
          return(path)
        }
        
        q <- c(q, nxt)
      }
    }
  }
  
  character(0)
}

build_dot_path <- function(node_tbl, edge_df, path_nodes) {
  path_edges <- tibble(from = head(path_nodes, -1), to = tail(path_nodes, -1))
  
  node_lines <- map_chr(seq_len(nrow(node_tbl)), function(i) {
    nid <- node_tbl$id[i]
    lab <- gsub('"', "", node_tbl$label[i])
    if (nid %in% path_nodes) {
      paste0('"', nid, '" [label="', lab, '", style="filled", fillcolor="#ffe08a", penwidth=2];')
    } else {
      paste0('"', nid, '" [label="', lab, '"];')
    }
  })
  
  edge_lines <- map_chr(seq_len(nrow(edge_df)), function(i) {
    a <- edge_df$from[i]
    b <- edge_df$to[i]
    on_path <- any(
      (path_edges$from == a & path_edges$to == b) |
        (path_edges$from == b & path_edges$to == a)
    )
    if (on_path) {
      paste0('"', a, '" -> "', b, '" [color="#d7263d", penwidth=3];')
    } else {
      paste0('"', a, '" -> "', b, '" [color="gray70"];')
    }
  })
  
  paste0(
    "digraph relation_path {\n",
    "  graph [layout=dot, rankdir=TB];\n",
    "  node [shape=box];\n",
    "  ", paste(node_lines, collapse = "\n  "), "\n",
    "  ", paste(edge_lines, collapse = "\n  "), "\n",
    "}\n"
  )
}