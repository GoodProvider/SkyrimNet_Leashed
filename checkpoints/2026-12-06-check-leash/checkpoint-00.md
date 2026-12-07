user says
```
Double bug I encountered today. For one it appears SNL neither sends nor respect DHLP events, which risks it barging in on other adult mods scenes (as in this case) or vice versa.
Next bug was that SNL did replace a leash  applied by another mod. It correctly left the PC off the list of available targets, since she was already leashed. The LLM picked the PC anyway (no idea how or why, likely because of the narration, aka never trust an LLM's decision-making), and SNL's LeashedToHolder (in SkyrimNet_Leashed_Actions.psc) never checks whether the target is already leashed. It just relies on the LLM not picking anyone not on the list, and just replaces whatever leash is there, including leashes it didn't create. 
```