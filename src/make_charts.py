"""Make the README charts from the analysis queries in sql/analysis."""

from pathlib import Path

import duckdb
import matplotlib.dates as mdates
import matplotlib.pyplot as plt
import matplotlib.ticker as mticker
from matplotlib.colors import LinearSegmentedColormap, LogNorm
import pandas as pd

DB = "fleet.duckdb"
CHARTS_DIR = Path("charts")
SQL_DIR = Path("sql/analysis")

# each category keeps the same colour on every chart
BLUE, ORANGE, AQUA, YELLOW = "#257de0", "#f47230", "#00b894", "#f2a600"
GREY = "#9c9c9c"
RED, NEUTRAL = "#ec4647", "#efefef"  # heatmap: blue = lower, red = higher
TEXT, TEXT_MUTED, GRID = "#191919", "#666666", "#e5e5e5"
SOURCE = "Source: CEPiK, first registrations in Poland, July 2024 – June 2026"

plt.rcParams.update({
    "font.size": 10,
    "text.color": TEXT,
    "axes.labelcolor": TEXT_MUTED,
    "axes.edgecolor": GRID,
    "axes.spines.top": False,
    "axes.spines.right": False,
    "axes.spines.left": False,
    "axes.grid": True,
    "axes.grid.axis": "y",
    "grid.color": GRID,
    "grid.linewidth": 1,
    "xtick.color": TEXT_MUTED,
    "ytick.color": TEXT_MUTED,
    "ytick.left": False,
    "lines.linewidth": 2,
    "lines.solid_capstyle": "round",
    "figure.facecolor": "white",
    "axes.facecolor": "white",
    "axes.axisbelow": True,
})

CHARTS_DIR.mkdir(exist_ok=True)
con = duckdb.connect(DB, read_only=True)


def run_sql_file(name):
    """Run a .sql file from sql/analysis and return the result as a DataFrame."""
    query = (SQL_DIR / name).read_text(encoding="utf-8")
    return con.execute(query).df()


def format_month_axis(ax):
    ax.xaxis.set_major_locator(mdates.MonthLocator(bymonth=[1, 7]))
    ax.xaxis.set_major_formatter(mdates.DateFormatter("%b %Y"))


def spread_labels(values, min_gap):
    order = sorted(range(len(values)), key=lambda i: values[i])
    placed = list(values)
    for prev, cur in zip(order, order[1:]):
        if placed[cur] - placed[prev] < min_gap:
            placed[cur] = placed[prev] + min_gap
    return placed


def add_titles(fig, title, subtitle):
    fig.text(0.02, 0.97, title, fontsize=13, fontweight="bold", va="top")
    fig.text(0.02, 0.915, subtitle, fontsize=10, color=TEXT_MUTED, va="top")
    fig.text(0.02, 0.02, SOURCE, fontsize=8, color=TEXT_MUTED)


def save(fig, name):
    fig.savefig(CHARTS_DIR / name, dpi=150)
    plt.close(fig)


# 1. Chinese brands among new cars ------------------------------------------

df = run_sql_file("chinese_brands_share.sql")
df["date"] = pd.to_datetime(df["period"], format="%Y%m")

fig, ax = plt.subplots(figsize=(9, 5))
fig.subplots_adjust(left=0.07, right=0.9, top=0.8, bottom=0.12)
ax.plot(df["date"], df["chinese_share_pct"], color=BLUE)
for row in (df.iloc[0], df.iloc[-1]):
    ax.plot(row["date"], row["chinese_share_pct"], "o", color=BLUE,
            markersize=8, markeredgecolor="white", markeredgewidth=2)
    ax.annotate(f"{row['chinese_share_pct']:.0f}%", (row["date"], row["chinese_share_pct"]),
                xytext=(8, 0), textcoords="offset points", va="center", fontsize=10)
ax.set_ylim(0, 14)
format_month_axis(ax)
ax.yaxis.set_major_formatter(mticker.PercentFormatter(decimals=0))
add_titles(fig, "Chinese brands went from 1 in 50 new cars to about 1 in 9",
           "Share of new cars from Chinese brands, by month (a lower bound)")
save(fig, "chinese_brands_share.png")


# 2. Fuel mix, new and used cars side by side --------------------------------

df = run_sql_file("fuel_mix_trend.sql")
df["date"] = pd.to_datetime(df["period"], format="%Y%m")
fuels = [
    ("hybrid_petrol", "Petrol hybrid", BLUE),
    ("petrol", "Petrol", ORANGE),
    ("diesel", "Diesel", AQUA),
    ("hybrid_diesel", "Diesel hybrid", RED),
    ("electric", "Electric", YELLOW),
    ("other", "LPG and other", GREY),
]

fig, axes = plt.subplots(1, 2, figsize=(11, 5.5), sharey=True)
fig.subplots_adjust(left=0.06, right=0.88, top=0.78, bottom=0.12, wspace=0.35)
for ax, condition, panel_title in zip(axes, ["new", "used"], ["New cars", "Used cars"]):
    part = df[df["condition"] == condition]
    ends = []
    for fuel, label, colour in fuels:
        line = part[part["fuel"] == fuel].sort_values("date")
        ax.plot(line["date"], line["share_pct"], color=colour, label=label)
        ends.append((label, line.iloc[-1]))
    label_y = spread_labels([last["share_pct"] for _, last in ends], min_gap=2.8)
    for (label, last), y in zip(ends, label_y):
        ax.annotate(label, (last["date"], y), xytext=(6, 0),
                    textcoords="offset points", va="center", fontsize=9)
    ax.set_title(panel_title, loc="left", fontsize=11, fontweight="bold")
    ax.set_ylim(0, 55)
    ax.yaxis.set_major_formatter(mticker.PercentFormatter(decimals=0))
    format_month_axis(ax)
fig.legend(*axes[0].get_legend_handles_labels(), loc="upper right", ncol=3,
           frameon=False, bbox_to_anchor=(0.98, 0.9), fontsize=9)
add_titles(fig, "Among new cars, hybrids overtook petrol. Used cars barely changed",
           "Share of registrations by fuel, by month")
save(fig, "fuel_mix_new_vs_used.png")


# 3. Age at first registration ---------------------------------------------

df = run_sql_file("age_at_registration.sql")
table = df.pivot_table(index="age", columns="origin", values="registrations",
                       aggfunc="sum", fill_value=0)
groups = [
    ("new", "New", BLUE),
    ("used_import", "Used, imported", ORANGE),
    ("used_domestic", "Used, bought in Poland", AQUA),
]

fig, ax = plt.subplots(figsize=(10, 5.5))
fig.subplots_adjust(left=0.09, right=0.97, top=0.76, bottom=0.14)
bottom = pd.Series(0, index=table.index)
for origin, label, colour in groups:
    values = table[origin] / 1000
    ax.bar(table.index, values, bottom=bottom, color=colour, label=label,
           width=0.8, edgecolor="white", linewidth=2)
    bottom += values
ax.set_xticks([0, 5, 10, 15, 20, 25], ["0", "5", "10", "15", "20", "25+"])
ax.set_xlabel("Age when first registered in Poland (years)")
ax.set_ylabel("Vehicles (thousands)")
ax.yaxis.set_major_formatter(mticker.StrMethodFormatter("{x:,.0f}"))
ax.legend(frameon=False, loc="upper right")
add_titles(fig, "Vehicles arrive either brand new or around 10 years old",
           "Vehicles by age at first registration, all regions. A new car built the year\n"
           "before it is registered shows up as 1 year old.")
save(fig, "age_at_registration.png")


# 4. Region profile -----------------------------------------------------------

df = run_sql_file("region_profile.sql").sort_values("new_share_pct", ascending=False)

fig, (left, right) = plt.subplots(1, 2, figsize=(10, 6.5), sharey=True)
fig.subplots_adjust(left=0.2, right=0.96, top=0.78, bottom=0.11, wspace=0.12)
panels = [
    (left, "new_share_pct", "New cars, share of registrations", (0, 50), "{:.0f}%"),
    (right, "used_import_avg_age", "Used imports, average age (years)", (10, 14), "{:.1f}"),
]
for ax, column, panel_title, limits, fmt in panels:
    ax.grid(axis="y", visible=False)
    ax.grid(axis="x", visible=True)
    ax.plot(df[column], df["voivodeship_name"], "o", color=BLUE,
            markersize=9, markeredgecolor="white", markeredgewidth=2)
    for row in (df.loc[df[column].idxmin()], df.loc[df[column].idxmax()]):
        ax.annotate(fmt.format(row[column]), (row[column], row["voivodeship_name"]),
                    xytext=(9, 0), textcoords="offset points", va="center", fontsize=9)
    ax.set_xlim(*limits)
    ax.set_title(panel_title, loc="left", fontsize=10, fontweight="bold")
    ax.tick_params(axis="y", length=0, labelcolor=TEXT)
left.xaxis.set_major_formatter(mticker.PercentFormatter(decimals=0))
add_titles(fig, "Lubelskie, Podkarpackie and Świętokrzyskie register the fewest new cars",
           "Mazowieckie and fleet-heavy cities (Gdańsk, Gdynia, Katowice) are left out,\n"
           "because leasing companies register many cars there.")
save(fig, "region_profile.png")


# 5. Brand shares by region --------------------------------------------------

df = run_sql_file("brand_share_by_region.sql")
brand_order = (df.drop_duplicates("brand")
                 .sort_values("national_share_pct", ascending=False)["brand"].tolist())
region_order = sorted(df["voivodeship_name"].unique())
grid = (df.pivot(index="voivodeship_name", columns="brand", values="index_vs_country")
          .loc[region_order, brand_order])


def brand_label(name):
    return name if name in ("BMW",) else name.title()


fig, ax = plt.subplots(figsize=(10, 7))
fig.subplots_adjust(left=0.2, right=0.88, top=0.8, bottom=0.17)
ax.grid(False)
cmap = LinearSegmentedColormap.from_list("diverging", [BLUE, NEUTRAL, RED])
mesh = ax.pcolormesh(grid.values, cmap=cmap, norm=LogNorm(vmin=0.5, vmax=2),
                     edgecolors="white", linewidth=2)
ax.set_xticks([i + 0.5 for i in range(len(brand_order))],
              [brand_label(b) for b in brand_order], rotation=30, ha="right")
ax.set_yticks([i + 0.5 for i in range(len(region_order))], region_order)
ax.invert_yaxis()
ax.tick_params(length=0, labelcolor=TEXT)
ax.spines["bottom"].set_visible(False)
bar = fig.colorbar(mesh, ax=ax, fraction=0.04, pad=0.03)
bar.set_ticks([0.5, 0.67, 1, 1.5, 2], labels=["half", "", "same as Poland", "", "double"])
bar.ax.minorticks_off()
bar.outline.set_visible(False)
bar.ax.tick_params(length=0, labelcolor=TEXT_MUTED, labelsize=9)
add_titles(fig, "Same top brands everywhere, but not the same shares",
           "Share of each brand among used cars in a region, compared with Poland as a whole.\n"
           "Mazowieckie is left out.")
save(fig, "brand_share_by_region.png")
