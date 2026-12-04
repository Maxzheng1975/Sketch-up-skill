# encoding: utf-8
# Minimal SketchUp modelling job submitted through the queue bridge.
require 'C:/Users/57488/.workbuddy/sketchup-modeler/scripts/su_helper'

model = Sketchup.active_model
entities = model.active_entities
entities.clear!

SUHelper.box(entities, [0, 0, 0], [4000, 3000, 300], 'Slab')

SUHelper.finish(model, 'C:/Users/57488/Documents/sketchup-modeler-example.skp',
                'elements' => 1)
