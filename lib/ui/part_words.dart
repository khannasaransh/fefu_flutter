import '../lung3d/parts.dart';

typedef PartWords = ({String name, String about, String harm});

/// What each part is, and what smoke and dirty air do to it.
extension PartText on LungPart {
  PartWords get words => switch (this) {
    LungPart.rightUpperLobe => (
      name: 'Right upper lobe',
      about:
          'The top of the right lung. The right lung has three lobes, each '
          'with its own airway and blood supply. The horizontal fissure below '
          'separates it from the middle lobe.',
      harm:
          'Smoking-related emphysema, where air sacs break down, often starts '
          'in the upper lobes.',
    ),
    LungPart.rightMiddleLobe => (
      name: 'Right middle lobe',
      about:
          'A small wedge at the front, found only on the right. The left lung '
          'gives up that space to the heart.',
      harm:
          'Its airway is narrow, so mucus from smoking or an infection can '
          'block it.',
    ),
    LungPart.rightLowerLobe => (
      name: 'Right lower lobe',
      about:
          'The largest part of the right lung, mostly at the back. The '
          'slanting oblique fissure separates it from the lobes above.',
      harm:
          'Smoking weakens the lungs’ defences, which makes chest infections '
          'more likely.',
    ),
    LungPart.leftUpperLobe => (
      name: 'Left upper lobe',
      about:
          'The top and front of the left lung. The left lung has two lobes and '
          'a dent, the cardiac notch, where the heart sits.',
      harm:
          'As on the right, smoking-related emphysema often starts in the '
          'upper lobe.',
    ),
    LungPart.lingula => (
      name: 'Lingula',
      about:
          'A tongue-shaped part of the left upper lobe, next to the heart. It '
          'is the left lung’s match for the middle lobe.',
      harm: 'Its long, narrow airway can hold on to mucus after an infection.',
    ),
    LungPart.leftLowerLobe => (
      name: 'Left lower lobe',
      about: 'Most of the back of the left lung, resting on the diaphragm.',
      harm:
          'Smoking weakens the lungs’ defences, which makes chest infections '
          'more likely.',
    ),
    LungPart.larynx => (
      name: 'Larynx (voice box)',
      about:
          'Holds the vocal cords. The leaf-shaped epiglottis on top closes '
          'when you swallow, to keep food out.',
      harm:
          'Smoke irritates the vocal cords and makes the voice hoarse. Smoking '
          'also causes cancer here.',
    ),
    LungPart.trachea => (
      name: 'Trachea (windpipe)',
      about:
          'The main pipe for air. Its lining has tiny moving hairs, called '
          'cilia, that sweep dust and mucus up and out.',
      harm:
          'Smoke slows and damages the cilia, so mucus builds up. They recover '
          'after quitting.',
    ),
    LungPart.cartilageRings => (
      name: 'Cartilage rings',
      about:
          'C-shaped rings that hold the windpipe open. The gap at the back '
          'leaves room for food going down behind it.',
      harm:
          'Smoke mostly harms the lining inside the rings, not the rings '
          'themselves.',
    ),
    LungPart.mainBronchi => (
      name: 'Main bronchi',
      about:
          'The windpipe splits in two, one branch for each lung. The right one '
          'is wider and steeper.',
      harm:
          'Years of smoke can keep them inflamed and full of mucus. That is '
          'chronic bronchitis.',
    ),
    LungPart.lobarBronchi => (
      name: 'Lobar bronchi',
      about: 'One airway for each lobe: three on the right, two on the left.',
      harm: 'Smoke and dirty air swell their lining, which narrows the airway.',
    ),
    LungPart.segmentalBronchi => (
      name: 'Segmental bronchi',
      about:
          'Each lobe is divided into segments that work on their own, and each '
          'has an airway like these.',
      harm:
          'Fine particles land here and further down, and can cause coughing '
          'and wheezing.',
    ),
    LungPart.bronchioles => (
      name: 'Bronchioles',
      about:
          'The smallest airways, many under a millimetre wide. A real lung has '
          'tens of thousands; only some are drawn.',
      harm:
          'Smoking damages these first, often years before any symptoms '
          'appear.',
    ),
    LungPart.alveoli => (
      name: 'Alveoli (air sacs)',
      about:
          'Oxygen passes into the blood here. You have hundreds of millions. '
          'One cluster is drawn far larger than life.',
      harm:
          'PM2.5 is small enough to reach them. Smoking can destroy their '
          'walls, and those do not grow back.',
    ),
    LungPart.capillaries => (
      name: 'Capillaries',
      about:
          'Blood vessels thinner than a hair, wrapped around the air sacs. '
          'Blood arrives low in oxygen (blue) and leaves full of it (red).',
      harm:
          'Carbon monoxide from smoke takes oxygen’s place in the blood. The '
          'finest particles can pass into it.',
    ),
    LungPart.pulmonaryArteries => (
      name: 'Pulmonary arteries',
      about:
          'Carry blood that needs oxygen from the heart to the lungs. They are '
          'drawn blue; real blood is always red.',
      harm:
          'Long-term lung damage can raise the pressure in them and strain the '
          'heart.',
    ),
    LungPart.pulmonaryVeins => (
      name: 'Pulmonary veins',
      about: 'Bring blood full of oxygen back to the heart.',
      harm:
          'With damaged air sacs, the blood they carry holds less oxygen, so '
          'you get out of breath sooner.',
    ),
    LungPart.lymphNodes => (
      name: 'Lymph nodes',
      about:
          'Small filters where the airways enter the lungs. Immune cells here '
          'deal with germs and dust.',
      harm:
          'Soot from smoke and dirty air collects in them and can turn them '
          'black.',
    ),
    LungPart.pleura => (
      name: 'Pleura',
      about:
          'Two thin, slippery layers around each lung that let it slide as you '
          'breathe.',
      harm:
          'An infection can inflame it, which makes breathing in hurt sharply.',
    ),
    LungPart.diaphragm => (
      name: 'Diaphragm',
      about:
          'The main breathing muscle. It pulls down to draw air in and relaxes '
          'to let it out.',
      harm:
          'When smoking traps air in the lungs, it is pushed flat and has to '
          'work harder.',
    ),
    LungPart.heart => (
      name: 'Heart',
      about:
          'Not part of the lungs, but their closest partner. It sends all your '
          'blood through them.',
      harm: 'Smoking and long-term PM2.5 both raise the risk of heart disease.',
    ),
  };
}
