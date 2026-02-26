library(shiny)
library(tidyverse)
library(stringr)
library(purrr)
library(tidyr)
library(DiagrammeR)
library(gt)

source("functions.R")

server <- function(input, output, session) {
  
  # Load GEDCOM
  ged_data <- reactive({
    if (!is.null(input$gedcom_file) && nzchar(input$gedcom_file$datapath)) {
      read_gedcom_tidy(input$gedcom_file$datapath)
    } else {
      list(individuals = tibble(), families = tibble())
    }
  })
  
  individuals <- reactive(ged_data()$individuals)
  families    <- reactive(ged_data()$families)
  
  # Update dropdowns when data loads
  observeEvent(individuals(), {
    ind <- individuals()
    if (nrow(ind) == 0) return()
    
    locs <- ind %>%
      pull(birth_place) %>%
      unique() %>%
      discard(~ is.na(.x) || .x == "") %>%
      sort()
    
    updateSelectInput(session, "loc_filter", choices = c("All", locs), selected = "All")
    
    choices_named <- setNames(ind$id, paste0(ind$name, " (", ind$id, ")"))
    updateSelectInput(session, "root_id", choices = choices_named, selected = ind$id[1])
    updateSelectInput(session, "path_a",  choices = choices_named, selected = ind$id[1])
    updateSelectInput(session, "path_b",  choices = choices_named, selected = ind$id[min(2, nrow(ind))])
  }, ignoreInit = TRUE)
  
  # Filters 
  filtered_individuals <- reactive({
    ind <- individuals()
    if (nrow(ind) == 0) return(ind)
    
    out <- ind
    
    if (nzchar(input$name_search %||% "")) {
      pat <- str_to_lower(input$name_search)
      out <- out %>% filter(str_detect(str_to_lower(name), fixed(pat)))
    }
    
    if (!is.null(input$loc_filter) && input$loc_filter != "All") {
      out <- out %>% filter(birth_place == input$loc_filter)
    }
    
    out
  })
  
  pedigree_subset <- reactive({
    ind <- individuals()
    fam <- families()
    if (nrow(ind) == 0 || nrow(fam) == 0 || is.null(input$root_id)) {
      return(list(sub_individuals = ind[0, ], sub_families = fam[0, ]))
    }
    
    ancestor_ids <- get_ancestor_ids(
      root_id = input$root_id,
      generations = as.integer(input$gen_filter),
      branch = input$branch_filter,
      individuals = ind,
      families = fam
    )
    
    sub_individuals <- ind %>% filter(id %in% ancestor_ids)
    id_pattern <- paste0("(", paste(ancestor_ids, collapse = "|"), ")")
    
    sub_families <- fam %>%
      filter(
        husb %in% ancestor_ids |
          wife %in% ancestor_ids |
          if_else(is.na(children), FALSE, str_detect(children, id_pattern))
      )
    
    list(sub_individuals = sub_individuals, sub_families = sub_families)
  })
  
  # Value boxes
  output$count_individuals <- renderText(scales::comma(nrow(filtered_individuals())))
  output$count_families <- renderText({
    sub <- pedigree_subset()
    scales::comma(nrow(sub$sub_families))
  })
  
  # Individuals table
  output$indi_table <- gt::render_gt({
    ind <- filtered_individuals()
    
    if (nrow(ind) == 0) {
      return(gt::gt(tibble(Message = "Upload a GEDCOM file to view records.")))
    }
    
    ind %>%
      transmute(
        Individual_ID  = id,
        Name           = name,
        Birth_Year     = map_int(birth_date_raw, get_year),
        Birth_Location = birth_place,
        Family_as_Child = famc
      ) %>%
      gt() %>%
      fmt_missing(columns = everything(), missing_text = "") %>%
      tab_options(table.font.size = px(14))
  })
  
  # Pedigree graph
  output$pedigree_graph <- DiagrammeR::renderGrViz({
    sub <- pedigree_subset()
    sub_ind <- sub$sub_individuals
    
    ind <- individuals()
    fam <- families()
    
    if (nrow(sub_ind) == 0) {
      return(grViz('digraph { node [shape=box]; "Upload a GEDCOM file" }'))
    }
    
    ped_edges <- build_pedigree_edges(sub_ind, ind, fam)
    
    if (nrow(ped_edges) == 0) {
      return(grViz('digraph { node [shape=box]; "No pedigree edges available. Try branch=all or increase generations." }'))
    }
    
    node_tbl <- sub_ind %>% transmute(id = id, label = name) %>% distinct()
    grViz(build_dot_pedigree(node_tbl, ped_edges))
  })
  
  # Relationship path: compute on button
  path_result <- eventReactive(input$compute_path, {
    ind <- individuals()
    fam <- families()
    req(nrow(ind) > 0, nrow(fam) > 0, input$path_a, input$path_b)
    
    parent_child <- map_dfr(ind$id, function(cid) {
      p <- get_parents(cid, ind, fam)
      tibble(child = cid, father = p$father, mother = p$mother)
    }) %>%
      pivot_longer(cols = c(father, mother), values_to = "parent") %>%
      filter(!is.na(parent)) %>%
      transmute(from = parent, to = child) %>%
      distinct()
    
    spouse_edges <- fam %>%
      filter(!is.na(husb), !is.na(wife)) %>%
      transmute(from = husb, to = wife) %>%
      distinct()
    
    edge_df <- bind_rows(parent_child, spouse_edges) %>% distinct()
    adj <- make_adjacency(edge_df)
    path_nodes <- bfs_path(input$path_a, input$path_b, adj)
    
    list(edge_df = edge_df, path_nodes = path_nodes)
  })
  
  output$path_table <- gt::render_gt({
    ind <- individuals()
    res <- path_result()
    
    if (is.null(res) || length(res$path_nodes) == 0) {
      return(gt::gt(tibble(Message = "Click 'Compute relationship path' to find a connection (if one exists).")))
    }
    
    ids <- res$path_nodes
    nm  <- ind$name[match(ids, ind$id)]
    
    tibble(
      Step = seq_along(ids),
      Individual_ID = ids,
      Name = nm
    ) %>%
      gt() %>%
      tab_header(title = "Connection Path (Shortest Found)") %>%
      tab_options(table.font.size = px(14))
  })
  
  output$path_message <- renderUI({
    res <- path_result()
    if (is.null(res)) return(NULL)
    
    if (length(res$path_nodes) == 0) {
      tags$div(
        tags$b("No path found."),
        tags$div("This can happen if the two people are disconnected or if relationship links are missing.")
      )
    } else {
      tags$div(
        tags$b("Path found!"),
        tags$div(paste("Steps:", length(res$path_nodes)))
      )
    }
  })
  
  output$path_graph <- DiagrammeR::renderGrViz({
    ind <- individuals()
    res <- path_result()
    
    if (is.null(res)) {
      return(grViz('digraph { node [shape=box]; "Click Compute relationship path" }'))
    }
    
    if (length(res$path_nodes) == 0) {
      return(grViz('digraph { node [shape=box]; "No relationship path found." }'))
    }
    
    node_tbl <- ind %>% transmute(id = id, label = name) %>% distinct()
    grViz(build_dot_path(node_tbl, res$edge_df, res$path_nodes))
  })
}