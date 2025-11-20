FAMILY  = artix7
PART    = xc7a35tcsg324-1
PROJECT = bt_uart
CHIPDB  = ${ARTIX7_CHIPDB}
SOURCE_DIR = ./source
CABLE = ft2232

SOURCES = $(wildcard source/*.v)
TOP_SOURCES = $(wildcard source/${PROJECT}.v)
ADDITIONAL_SOURCES = $(filter-out $(TOP_SOURCES),$(SOURCES))

include ./openXC7.mk