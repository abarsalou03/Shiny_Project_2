library(shiny)
library(bslib)
library(DiagrammeR)
library(gt)

ui <- page_navbar(
  title = "GEDCOM Explorer + Relationship Tools",
  
  nav_panel(
    "GEDCOM Record Explorer",
    
    layout_sidebar(
      sidebar = sidebar(
        fileInput("gedcom_file", "Upload GEDCOM (.ged)", accept = c(".ged", ".txt")),
        textInput("name_search", "Search name or surname", value = ""),
        selectInput("loc_filter", "Filter by birth location", choices = "All", selected = "All"),
        sliderInput("gen_filter", "Generations (ancestors)", min = 1, max = 8, value = 4, step = 1),
        radioButtons("branch_filter", "Branch", choices = c("all", "paternal", "maternal"), selected = "all"),
        selectInput("root_id", "Root individual", choices = character(0))
      ),
      
      layout_column_wrap(
        width = "350px",
        value_box("Individuals (filtered)", textOutput("count_individuals", inline = TRUE), showcase = icon("users")),
        value_box("Families (subset)", textOutput("count_families", inline = TRUE), showcase = icon("people-group")),
        fill = FALSE
      ),
      
      navset_card_tab(
        nav_panel(
          "Individual Records Table",
          card(
            full_screen = TRUE,
            card_header("Individual Records Table (gt)"),
            card_body(gt_output("indi_table"))
          )
        ),
        nav_panel(
          "Pedigree / Family Tree Diagram",
          card(
            full_screen = TRUE,
            card_header("Pedigree / Family Tree Diagram"),
            card_body(grVizOutput("pedigree_graph"))
          )
        )
      )
    )
  ),
  
  nav_panel(
    "Relationship Path Finder",
    
    layout_sidebar(
      sidebar = sidebar(
        selectInput("path_a", "Person A (e.g., adoptee)", choices = character(0)),
        selectInput("path_b", "Person B (potential relative)", choices = character(0)),
        actionButton("compute_path", "Compute relationship path", class = "btn-primary")
      ),
      
      layout_columns(
        card(
          full_screen = TRUE,
          card_header("Relationship Path Summary"),
          card_body(
            gt_output("path_table"),
            br(),
            uiOutput("path_message")
          )
        ),
        card(
          full_screen = TRUE,
          card_header("Highlighted Connection Path (DiagrammeR)"),
          card_body(grVizOutput("path_graph"))
        )
      )
    )
  ),
  
  nav_panel(
    "DNA Segment Overlap Explorer",
    card(
      card_header("DNA Segment Overlap Explorer"),
      card_body("Coming soon.")
    )
  )
)