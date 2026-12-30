# ADR-0057: The 3D lung is the avatar, and tells facts

**Status:** Proposed · 2026-12-30 · Changes the shape and the face in ADR-0025, and ends the split between the drawn and the 3D lung in ADR-0029 · Number 0056 is kept for the air files put aside in `docs/todo.md`

## Context
The owner found that the 3D view lacked something: it showed a realistic pink lung with a face of its own, whatever character the user had picked. The owner asked for 3D that matches the avatar, more fun, facts about lungs and about each part, what bad air and smoking do, and a fact on Home.

## Decision
- **One character, two views.** The 3D body is built from the same slices, colours, face and clothes as the drawing of each of the six looks (`lib/ui/character_body.dart`). A change to a look changes both. From the front they are nearly the same picture; the 3D one also has sides and a back.
- **The anatomy moves in.** Windpipe, airways, air sacs, vessels, heart and diaphragm are bent to fit inside the character. The five lobes and the lingula are areas of its skin, which light up when tapped. `assets/lung.bin` no longer holds lobes, and is a third smaller.
- **From outside only the character shows:** its lobes and its windpipe. The voice box, the rings and the heart are in See-through and Inside.
- **It is alive.** It breathes, blinks and wobbles when tapped. Inside, dots of air move in and out with each breath, blood flows to and from the heart, and the heart wears the same mood as the lung. With reduced motion everything stands still.
- **Examples of air.** In Explore the lung can be shown in clean air, dirty air, smoke, and after quitting, with a few sentences on what happens. The page says that these are examples, not a forecast. They never change the user's own lung.
- **500 facts,** each with its source on screen in Explore ([list](../research/lung-facts.md)). Every part has at least four of its own.
- **One fact on Home,** below the lung: a new one each day, and the next with a tap. It can also be about air quality or smoking, as the owner asked on 30 December 2026: these are spread evenly between the ones about lungs. Nothing about death or serious illness. It is left out when a card, a pause or a critical lung needs the attention, and in a very low window. On a small phone it takes the place of the line about how a calm lung feels, which its face shows anyway (ADR-0053).

## Rejected
- **A second, realistic model beside the character:** two lungs that look different, and twice the work for each new look.
- **Facts about death and serious illness on Home:** they are true, but not what someone opened the app for. They are one tap away, in Explore.

## Consequences
- Shapes inside are bent, so sizes are less true to life than before.
- The drawn windpipe is short, so the 3D view shows the real one only once the lung is opened.
- Facts age. The research note says what to look at again, and when.
- No doctor has read the facts or the examples yet.
