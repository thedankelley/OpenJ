#!/usr/bin/env python3
import json,pathlib
root=pathlib.Path(__file__).resolve().parents[1]/'data/packs/sample_original'
data=[
('SPACE',[('The planet nicknamed the Red Planet.','Mars'),('The star at the center of our solar system.','Sun'),('Earth has one natural satellite, named this.','Moon'),('This planet is famous for its large visible rings.','Saturn'),('The galaxy containing our solar system.','Milky Way')]),
('NUMBERS',[('The sum of two and three.','5'),('A triangle has this many sides.','3'),('The square of four.','16'),('The number of minutes in an hour.','60'),('The only even prime number.','2')]),
('NATURE',[('This insect makes honey.','Bee'),('This tall animal has an exceptionally long neck.','Giraffe'),('This process lets plants use sunlight to make sugars.','Photosynthesis'),('This ocean is the largest on Earth.','Pacific'),('This hard outer covering protects a turtle.','Shell')]),
('WORDS',[('The opposite of hot.','Cold'),('A word with the same meaning as another is called this.','Synonym'),('A noun that names a person, place, or thing specifically is this kind of noun.','Proper noun'),('This punctuation mark ends a direct question.','Question mark'),('A word that reads the same backward, like level.','Palindrome')]),
('KITCHEN',[('Water freezes at this Celsius temperature.','0'),('This grain is the main ingredient in traditional risotto.','Rice'),('This yellow citrus fruit is often squeezed into lemonade.','Lemon'),('Bread dough rises with the help of this fungus.','Yeast'),('This tool drains pasta through many small holes.','Colander')]),
('SHAPES',[('A round planar shape with all edge points equidistant from its center.','Circle'),('A solid with six equal square faces.','Cube'),('A polygon with eight sides.','Octagon'),('A line from the center of a circle to its edge.','Radius'),('Two lines in a plane that never meet are this.','Parallel')]),
('EARTH',[('The continent containing Kenya.','Africa'),('The imaginary line at zero degrees latitude.','Equator'),('This molten rock is called lava after it reaches the surface.','Magma'),('A scientist who studies weather.','Meteorologist'),('The process of liquid water becoming water vapor.','Evaporation')]),
('TOOLS',[('This tool drives nails.','Hammer'),('This tool measures temperature.','Thermometer'),('This optical instrument magnifies tiny objects.','Microscope'),('This tool indicates magnetic north.','Compass'),('This device measures atmospheric pressure.','Barometer')]),
('MUSIC',[('A standard violin has this many strings.','4'),('The speed of a piece of music.','Tempo'),('A group of singers performing together.','Choir'),('A keyboard instrument whose hammers strike strings.','Piano'),('The symbol indicating silence for a duration.','Rest')]),
('COMPUTING',[('A binary digit is known by this short name.','Bit'),('Eight bits form this unit.','Byte'),('The CPU abbreviation ends with this word.','Unit'),('This data structure follows first in, first out.','Queue'),('This search repeatedly halves a sorted search space.','Binary search')]),
('MATERIALS',[('This metal has the chemical symbol Fe.','Iron'),('This transparent material is often made from silica sand.','Glass'),('This natural fiber comes from sheep.','Wool'),('This metal has the chemical symbol Cu.','Copper'),('This form of carbon is used in pencil cores.','Graphite')]),
('MOVEMENT',[('The force that pulls objects toward Earth.','Gravity'),('Distance divided by time gives this quantity.','Speed'),('The SI unit of force.','Newton'),('Resistance between two surfaces rubbing together.','Friction'),('The tendency to resist a change in motion.','Inertia')])]
rounds=[]
for r in range(2):
 cats=[]
 for c,(name,qs) in enumerate(data[r*6:r*6+6]):
  cats.append({'id':f'r{r}c{c}','name':name,'clues':[{'id':f'r{r}c{c}q{i}','value':(i+1)*200*(r+1),'clue':q,'canonical_answer':a,'accepted_variants':[],'daily_double':c==r and i in ([2] if r==0 else [1,3])} for i,(q,a) in enumerate(qs)]})
 rounds.append({'id':f'round{r+1}','type':'standard','categories':cats})
episode={'id':'sample-001','title':'A Little of Everything','rounds':rounds,'final':{'category':'MEASUREMENT','clue':'This SI base unit measures thermodynamic temperature.','canonical_answer':'Kelvin','accepted_variants':['kelvins']}}
manifest={'schema_version':'1.0','id':'org.openj.original','title':'OpenJ Original Sampler','author':'OpenJ','description':'Sixty original general-knowledge clues and a final.','language':'en-US','license':'CC0-1.0','source_url':None,'episodes':['episodes/episode_0001.json']}
(root/'manifest.json').write_text(json.dumps(manifest,indent=2))
(root/'episodes/episode_0001.json').write_text(json.dumps(episode,indent=2))
(root/'LICENSE.txt').write_text('Original clue wording dedicated to the public domain under CC0-1.0.\n')
