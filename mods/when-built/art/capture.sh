# shellcheck shell=bash
# When Built's capture steps, sourced by the repo's art/capture.sh, which gives lua, shot, scene and
# matte: setup builds the scene of capture.lua, and each step retakes one part of it.
# shellcheck disable=SC2034 # read by art/capture.sh
STEPS="panels factory dome"

selected() { lua "Art.Select(\"$1\")"; sleep 1.5; }   # The panel takes a moment to open.

setup() {
  lua 'Art.Setup()'; sleep 3
  lua 'Art.Setup2()'; sleep 4
  lua 'SetGameSpeed("pause")'
}

panels() {
  for class in MartianUniversity HydroponicFarm SmartApartmentsCCP1 FreightStation; do
    lua "Art.Panel(\"$class\")"; sleep 2.5
    lua 'SetGameSpeed("pause")'
    selected panel; matte "$class"
  done

  lua 'Art.PanelDone()'
  selected unbuilt; matte DomeBasic
}

factory() {
  lua 'Art.Factory()'; lua 'Art.View("factory")'
  selected factory; matte site
  scene site-clean

  lua 'Art.Complete()'; sleep 4
  lua 'SetGameSpeed("pause") Art.View("factory")'
  selected factory; scene built-clean

  lua 'Art.OnlyOurNotification()'
  selected factory; matte built
}

dome() {
  lua 'Art.View("unbuilt")'
  selected unbuilt; scene dome-clean
}

teardown() { lua 'Art.Teardown()'; }
