library(sf)
library(dplyr)
library(readr)
library(mapgl)
library(shiny)
library(basecoat)
library(htmltools)

# Data ----------------------------------------------------------------------

years <- 1:10
predictors <- c("SAGEPLOT", "SHHT_PLOT", "log_well", "roads", "BARE_PLOT")

plots <- read_csv(
  "sampled_plot_fulldataset.csv",
  na = c("", "NA", "-9999"),
  show_col_types = FALSE
) |>
  filter(
    !is.na(SAGEPLOT),
    !is.na(SHHT_PLOT),
    !is.na(WELLDIST),
    !is.na(ALLRDS_1000_BAND),
    !is.na(BARE_PLOT)
  ) |>
  mutate(
    years_occ = rowSums(pmax(
      as.matrix(pick(matches("^y\\d+\\.1$"))),
      as.matrix(pick(matches("^y\\d+\\.2$")))
    )),
    surveyed_years = length(years),
    share_occ = years_occ / surveyed_years,
    log_well = log(WELLDIST),
    roads = ALLRDS_1000_BAND * 10,
    area = if_else(Plot_type == "reference", "Undeveloped", "Gas field"),
    tip = sprintf("Plot %s: rabbits in %d of 10 years", PLOT_ID, years_occ)
  )

model <- glm(
  reformulate(predictors, response = "share_occ"),
  family = binomial,
  weights = surveyed_years,
  data = plots
)

factors <- tibble(
  id = c("sage", "shrub", "well", "roads", "bare"),
  column = c("SAGEPLOT", "SHHT_PLOT", "WELLDIST", "roads", "BARE_PLOT"),
  name = c(
    "Sagebrush cover",
    "Shrub height",
    "Distance to a gas well",
    "Roads nearby",
    "Bare ground"
  ),
  step = c(1, 1, 100, 1, 1)
) |>
  rowwise() |>
  mutate(
    min = floor(min(plots[[column]]) / step) * step,
    max = ceiling(max(plots[[column]]) / step) * step,
    typical = round(median(plots[[column]]) / step) * step
  ) |>
  ungroup()

format_value <- function(id, value) {
  switch(
    id,
    sage = paste0(value, "%"),
    shrub = paste0(value, " cm"),
    well = paste0(format(value / 1000, nsmall = 1), " km"),
    roads = paste0(value, " m per hectare"),
    bare = paste0(value, "%")
  )
}

as_newdata <- function(values) {
  tibble(
    SAGEPLOT = values[["sage"]],
    SHHT_PLOT = values[["shrub"]],
    log_well = log(max(values[["well"]], min(plots$WELLDIST))),
    roads = values[["roads"]],
    BARE_PLOT = values[["bare"]]
  )
}

as_predictor_vector <- function(values) unlist(as_newdata(values))[predictors]

predict_home <- function(values) {
  unname(predict(model, as_newdata(values), type = "response"))
}

# How much each factor moves the log-odds away from a typical plot.
contributions <- function(values) {
  now <- as_predictor_vector(values)
  base <- as_predictor_vector(setNames(factors$typical, factors$id))
  setNames(coef(model)[predictors] * (now - base), factors$id)
}

scaled <- plots |>
  select(all_of(predictors)) |>
  scale()

nearest_plots <- function(values, n = 4) {
  x <- (as_predictor_vector(values) - attr(scaled, "scaled:center")) /
    attr(scaled, "scaled:scale")
  d <- sqrt(colSums((t(scaled) - x)^2))
  order(d)[seq_len(n)]
}

plots_sf <- plots |>
  select(PLOT_ID, years_occ, tip, X, Y) |>
  st_as_sf(coords = c("X", "Y"), crs = 26912) |>
  st_transform(4326)

occ_breaks <- c(0, 4, 7, 10)
occ_colors <- c("#efe6ef", "#dea9df", "#9b5a9c", "#4f2251")

moods <- list(
  list(min = 0.8, label = "Dream burrow", badge = "default"),
  list(min = 0.6, label = "Cozy", badge = "secondary"),
  list(min = 0.4, label = "Fixer-upper", badge = "outline"),
  list(min = 0, label = "Hard pass", badge = "destructive")
)
mood_for <- function(p) Find(\(m) p >= m$min, moods)

# UI ------------------------------------------------------------------------

rabbit_mark <- function(class = NULL) {
  HTML(sprintf(
    '<svg class="%s" viewBox="0 0 1024 1024" aria-hidden="true"><path d="m0.3 464.3c0 0-0.4 0.1 11.5-16.7 12-16.8 20.9-34.5 29.6-47.6 8.6-13 20.1-37.8 29.5-46.2 9.4-8.5 8.6-14.7 28.3-20.6 19.7-5.9 34-14.6 48.8-14.1 14.8 0.4 18.6 3.6 27-3.9 8.4-7.5 23.1-15.1 25.7-27 2.6-11.8-0.4-115.5-2.6-133.6-2.1-18.1 1.5-44.5 9-73.2 7.5-28.8 13.6-50.6 27-59.2 13.5-8.5 25.3-14.4 30.9-6.4 5.5 8.1 7 20.5 6.4 34.7-0.7 14.2 1.3 31.3 2.6 41.1 1.2 9.9 5.5 31.9 10.2 34.7 4.8 2.9 18-15.8 25.7-25.7 7.8-9.9 31.6-39.2 46.3-43.7 14.7-4.4 23.3-9.6 27-1.2 3.7 8.3 9.8 45.7 6.4 78.3-3.4 32.7-4.2 63.7-10.3 84.8-6.1 21.2-10 40-18 55.3-7.9 15.3-25.7 32.8-32.1 43.7-6.4 10.9-15 17.2-15.4 32.1-0.4 14.9 2.6 28.6 5.1 41.1 2.5 12.6 6.4 40.3 11.6 50.1 5.2 9.9 5.8 22.5 18 24.5 12.2 1.9 44.6-7.9 62.9-9 18.4-1.1 51.5 2.2 63 2.5 11.5 0.3 29.8-4.4 51.4-12.8 21.6-8.4 85.5-15.6 142.9-14.3 57.4 1.3 131.4 25.6 167.7 61.3 36.2 35.7 59.2 59.1 67.3 77.1 8.2 18.1 25.8 48.2 24.5 71.4-1.2 23.2 12.1 39.7 12.7 47.3 0.5 7.7 0.2 3.7 7.7 1.3 7.4-2.3 33-17.1 35.9-24.4 3-7.2 11.6 2.6 11.6 2.6 0 0 9.5-4 16.7 3.8 7.2 7.9 13.6 31.5 10.3 50.2-3.4 18.6-10.3 28.2-10.3 28.2 0 0-10.6 12.9-3.8 12.9 6.7-0.1-15.1 6.7-15.5 11.5-0.3 4.9-12.6 22.2-34.7 24.5-22 2.2-1.2 6.4-1.2 6.4 0 0-33-2.2-43.7 3.8-10.8 6.1-34.3 32.6-60.4 38.6-26.2 6-28.3 0-28.3 0 0 0-1.5 12.1 3.9 24.4 5.3 12.3 18.2 36.4 17.9 50.1-0.2 13.7-4.7 31.8-15.4 33.4-10.6 1.6-13.5 9.5-20.5 14.2-7.1 4.6-21.7 8.1-34.7 6.4-13-1.7-55.9 6.5-70.7 9-14.8 2.5-46.2 14.5-132.4 9-17.4-3.8-25.3-2-19.2-9 6-7 12.6-8.2 9-12.9-3.7-4.6-8.3-4.7 3.8-11.5 12.2-6.8 22-19.6 30.9-28.3 8.8-8.7 25.7-18.8 50.1-19.3 24.4-0.4 53.6 0 62.9-3.8 9.4-3.9 15.8-5.1 7.8-12.9-8.1-7.7-19-18.1-27-21.8-8.1-3.8-21.2-10.3-25.7-19.3-4.5-9-11.9-26-48.9-30.8-36.9-4.8-97.6-21.3-104-10.3-6.5 10.9-2.3 27.1-5.2 33.4-2.9 6.3-24.8 50.6-28.3 61.7-3.4 11.1-7.4 16.9-6.4 26.9 1 10.1 0.6 43-14.1 55.3-14.8 12.3-44.6 19.6-100.2 19.3-22.1-0.3-33.1-0.4-27-5.2 6.1-4.7 15.5-13.4 19.2-19.2 3.8-5.9 0.8-4.9-6.4-3.9-7.1 1-42.2 2.6-48.8 1.3-6.6-1.3-11-7.1-6.4-11.6 4.5-4.4 8.8-6.7 10.3-12.8 1.4-6.1 3.6-20 16.7-23.2 13.1-3.1 27.1-4.4 34.6-21.8 7.6-17.4 7-33.7 6.5-47.5-0.6-13.9 0.6-21 0-33.5-0.7-12.4-2.6-11.7-19.3-16.7-16.7-4.9-87.3-44.9-111.8-84.8-24.5-39.9-46.4-90.3-50.1-119.5-3.7-29.1-23.6-42.7-39.8-51.4-16.9-4-34.6-3.5-55.3-7.7-20.7-4.1-46.9-19.6-55.2-29.5-8.4-10-10.4-5.7-11.6-18-1.2-12.4 1.3-11.3-3.9-19.3-5.2-8-11.9-14.1-10.2-23.1z"/></svg>',
    class %||% ""
  ))
}

rabbit_row <- tags$div(
  class = "bab-rabbits",
  role = "img",
  `aria-label` = "Years out of ten with rabbits",
  lapply(years, \(t) tags$span(class = "bab-rabbit", rabbit_mark()))
)

rabbit_script <- tags$script(HTML(
  "
  Shiny.addCustomMessageHandler('bab-rabbits', function(n) {
    var row = document.querySelector('.bab-rabbits');
    var arrivals = 0;
    row.querySelectorAll('.bab-rabbit').forEach(function(el, i) {
      var on = i < n;
      if (on && !el.classList.contains('on')) {
        el.classList.remove('hop');
        void el.offsetWidth;
        el.style.animationDelay = (arrivals++ * 70) + 'ms';
        el.classList.add('hop');
      }
      el.classList.toggle('on', on);
    });
    row.setAttribute('aria-label', n + ' of 10 years with rabbits');
  });
"
))

slider_row <- function(i) {
  f <- factors[i, ]
  bc_slider(
    f$min,
    f$max,
    f$typical,
    id = f$id,
    label = f$name,
    description = textOutput(paste0(f$id, "_value"), inline = TRUE),
    step = f$step
  )
}

styles <- tags$style(HTML(
  "
  .bab-wrap { max-width: 72rem; margin: 0 auto; }
  :root { --bab-on: #9b5a9c; --bab-off: var(--border); }
  .dark { --bab-on: var(--primary); }
  .bab-brand { display: inline-flex; align-items: center; gap: 0.5rem; }
  .bab-brand svg, .bab-rabbit svg { transform: scaleX(-1); }
  .bab-brand svg { width: 1.6rem; height: auto; fill: currentColor; }
  .bab-score { font-size: 3rem; font-weight: 700; line-height: 1; }
  .bab-rabbits { display: grid; grid-template-columns: repeat(5, 1fr); gap: 1rem 1.25rem; padding: 0.5rem 0; }
  .bab-rabbit { display: block; }
  .bab-rabbit svg { display: block; width: 100%; height: auto; }
  .bab-rabbit path { fill: var(--bab-off); transition: fill 0.3s ease; }
  .bab-rabbit.on path { fill: var(--bab-on); }
  .bab-rabbit.hop { animation: bab-hop 0.55s ease-out both; }
  @keyframes bab-hop {
    0% { transform: translate(-12px, 0) rotate(0deg); }
    45% { transform: translate(-4px, -16px) rotate(-10deg); }
    75% { transform: translate(0, 0) rotate(2deg); }
    100% { transform: none; }
  }
  @media (prefers-reduced-motion: reduce) {
    .bab-rabbit.hop { animation: none; }
  }
  .bab-map { position: relative; flex: 1; min-height: 380px; }
  .bab-map > div { position: absolute; inset: 0; }
"
))

patch_sidebar <- bc_sidebar(
  id = "patch",
  aria_label = "Design your patch",
  header = tags$h2(class = "text-lg font-semibold", "Design your patch"),
  bc_field_group(
    aria_label = "Habitat",
    lapply(seq_len(nrow(factors)), slider_row)
  ),
  footer = tagList(
    bc_button("Dream home", id = "dream"),
    bc_button("Surprise me", id = "surprise", variant = "secondary"),
    bc_button("Start over", id = "reset", variant = "outline")
  )
)

ui <- bc_page_sidebar(
  bc_shiny_deps(theme = "theme.css"),
  styles,
  tags$div(
    class = "bab-wrap flex flex-col gap-6 p-2",
    tags$section(
      class = "prose bab-hero",
      tags$p(
        "Pygmy rabbits are the smallest rabbits in North America, and they live almost nowhere but sagebrush.",
        sprintf(
          "Design a patch of Wyoming sagebrush and see whether one would move in, based on ten years of surveys at %d real plots.",
          nrow(plots)
        )
      )
    ),
    tags$div(
      class = "grid gap-6 lg:grid-cols-2",
      bc_card(
        bc_card_header(
          "Would a rabbit move in?",
          tags$p("Based on the patch you designed."),
          bc_card_action(uiOutput("verdict_badge", inline = TRUE))
        ),
        bc_card_body(
          class = "flex flex-col gap-4",
          tags$div(
            class = "flex items-baseline justify-between gap-4",
            tags$div(
              class = "bab-score tabular-nums",
              textOutput("score", inline = TRUE)
            ),
            tags$p(
              class = "text-sm text-muted-foreground",
              "Chance rabbits live here in a given year"
            )
          ),
          rabbit_row,
          tags$p(
            class = "text-sm text-muted-foreground",
            textOutput("years_text", inline = TRUE)
          ),
          uiOutput("reasons")
        )
      ),
      bc_card(
        class = "flex flex-col",
        bc_card_header(
          "Where the surveyed plots are",
          tags$p(
            "Darker dots had rabbits in more years. Ringed dots are the plots most like your design."
          )
        ),
        bc_card_body(
          class = "flex flex-col flex-1",
          tags$div(class = "bab-map", maplibreOutput("map", height = "100%"))
        )
      )
    ),
    bc_toaster(),
    rabbit_script
  ),
  sidebar = patch_sidebar,
  title = tags$span(class = "bab-brand", rabbit_mark(), "Build-a-Burrow"),
  header = bc_theme_switcher()
)

# Server --------------------------------------------------------------------

server <- function(input, output, session) {
  values <- reactive({
    v <- lapply(
      factors$id,
      \(id) input[[id]] %||% factors$typical[factors$id == id]
    )
    setNames(unlist(v), factors$id)
  })

  chance <- reactive(predict_home(values()))
  mood <- reactive(mood_for(chance()))
  similar <- reactive(nearest_plots(values()))

  for (id in factors$id) {
    local({
      id <- id
      output[[paste0(id, "_value")]] <- renderText(format_value(
        id,
        values()[[id]]
      ))
    })
  }

  set_sliders <- function(v) {
    for (id in factors$id) {
      bc_update_slider(id, v[[id]])
    }
  }

  observeEvent(input$reset, set_sliders(setNames(factors$typical, factors$id)))

  observeEvent(input$dream, {
    b <- coef(model)[predictors]
    set_sliders(setNames(ifelse(b > 0, factors$max, factors$min), factors$id))
    bc_show_toast(bc_toast(
      "Dream home built",
      description = "Every slider is set to whatever rabbits liked best in the data.",
      category = "success"
    ))
  })

  observeEvent(input$surprise, {
    row <- slice_sample(plots, n = 1)
    v <- round(unlist(row[factors$column]) / factors$step) * factors$step
    set_sliders(setNames(pmin(pmax(v, factors$min), factors$max), factors$id))
    bc_show_toast(bc_toast(
      paste("Loaded plot", row$PLOT_ID),
      description = sprintf(
        "Real life: rabbits found in %d of 10 years.",
        row$years_occ
      )
    ))
  })

  expected_years <- reactive(round(chance() * 10))

  observe(session$sendCustomMessage("bab-rabbits", expected_years()))

  output$score <- renderText(paste0(round(chance() * 100), "%"))
  output$years_text <- renderText(sprintf(
    "Each rabbit is one year. Expect rabbits here about %d of every 10 years.",
    expected_years()
  ))
  output$verdict_badge <- renderUI(bc_badge(
    mood()$label,
    variant = mood()$badge
  ))

  output$reasons <- renderUI({
    k <- contributions(values())
    k <- k[order(-abs(k))][1:3]
    k <- k[abs(k) > 0.05]
    if (length(k) == 0) {
      return(tags$p(
        class = "text-sm text-muted-foreground",
        "This is right in line with a typical plot. Move a slider to see what matters."
      ))
    }
    bc_item_group(
      aria_label = "What's making the difference",
      lapply(names(k), function(id) {
        helps <- k[[id]] > 0
        bc_item(
          title = factors$name[factors$id == id],
          description = paste(
            format_value(id, values()[[id]]),
            if (helps) {
              "is helping compared with a typical plot"
            } else {
              "is holding it back compared with a typical plot"
            }
          ),
          actions = bc_badge(
            if (helps) "Helps" else "Hurts",
            variant = if (helps) "secondary" else "outline"
          ),
          size = "sm",
          role = "listitem"
        )
      })
    )
  })

  output$map <- renderMaplibre({
    maplibre(style = carto_style("positron"), bounds = plots_sf) |>
      add_circle_layer(
        id = "plots",
        source = plots_sf,
        circle_color = interpolate(
          "years_occ",
          values = occ_breaks,
          stops = occ_colors
        ),
        circle_radius = 5,
        circle_opacity = 0.9,
        circle_stroke_color = "#ffffff",
        circle_stroke_width = 0.5,
        tooltip = "tip"
      ) |>
      add_circle_layer(
        id = "similar",
        source = plots_sf[isolate(similar()), ],
        circle_color = "rgba(0, 0, 0, 0)",
        circle_radius = 10,
        circle_stroke_color = "#4f2251",
        circle_stroke_width = 2.5,
        tooltip = "tip"
      ) |>
      add_continuous_legend(
        "Years with rabbits",
        values = occ_breaks,
        colors = occ_colors,
        position = "bottom-left"
      )
  })

  observe({
    maplibre_proxy("map") |>
      set_source("similar", plots_sf[similar(), ])
  })
}

shinyApp(ui, server)
