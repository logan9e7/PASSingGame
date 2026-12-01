"""Original Passing Game character mesh/rig generator. Blender 4.3+.
Run: blender -b --python tools/art/build_characters.py -- /absolute/repo
No third-party models/textures. Exports ten skinned GLBs with Idle/Run/Jump clips.
"""
import bpy, math, random, sys, json
from pathlib import Path
from mathutils import Vector
ROOT = Path(sys.argv[sys.argv.index('--')+1]); OUT=ROOT/'assets/characters';OUT.mkdir(parents=True,exist_ok=True)
ROSTER=[
 ('arin','Arin','b97b50','b8cf3e','343943','curls','tee','shorts'),
 ('tara','Tara','795038','a68ad0','49505f','bun','jacket','pants'),
 ('kavi','Kavi','c39168','e98b66','343c59','waves_band','sleeveless','shorts'),
 ('nila','Nila','ac764f','3e7c7f','39444c','bob','tee','pants'),
 ('dev','Dev','8d5b3f','699ccf','57405e','side','jacket','shorts'),
 ('mira','Mira','c68d61','edab83','355d50','pony','tee','pants'),
 ('dhruv','Dhruv','ad7851','4d52a5','3e414b','side','tee','shorts'),
 ('vamshi','Vamshi','b27e56','9664b1','454559','quiff','jacket','pants'),
 ('sai','Sai','855739','9acbad','303e5d','curly_pony','tee','shorts'),
 ('yash','Yash','c18c60','b85e50','333d58','waves_band','sleeveless','pants')]
material_cache={}; parts=[]; rig=None

def mat(name,hexcolor):
 if name in material_cache:return material_cache[name]
 c=[int(hexcolor[i:i+2],16)/255 for i in (0,2,4)]
 c=[x/12.92 if x<.04045 else ((x+.055)/1.055)**2.4 for x in c]
 m=bpy.data.materials.new(name);m.diffuse_color=(*c,1);m.use_nodes=True
 m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(*c,1)
 m.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=.82
 material_cache[name]=m;return m

def finish(obj,name,material,bone):
 obj.name=name;obj.data.materials.append(material)
 for p in obj.data.polygons:p.use_smooth=True
 bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 vg=obj.vertex_groups.new(name=bone);vg.add(list(range(len(obj.data.vertices))),1,'REPLACE')
 parts.append(obj);return obj

def ball(name,loc,scale,material,bone='Head',segments=12,rings=8):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=segments,ring_count=rings,location=loc)
 o=bpy.context.object;o.scale=scale;return finish(o,name,material,bone)

def bar(name,a,b,r1,r2,material,bone='Spine',vertices=12):
 a,b=Vector(a),Vector(b);v=b-a
 bpy.ops.mesh.primitive_cone_add(vertices=vertices,radius1=r1,radius2=r2,depth=v.length,location=(a+b)/2)
 o=bpy.context.object;o.rotation_euler=v.to_track_quat('Z','Y').to_euler();return finish(o,name,material,bone)

def loft(name,rings,material,bone):
 vertices=[];faces=[];n=16
 for z,rx,ry in rings:
  for i in range(n):
   a=i*math.tau/n;vertices.append((rx*math.cos(a),ry*math.sin(a),z))
 for j in range(len(rings)-1):
  for i in range(n):
   k=j*n+i;l=j*n+(i+1)%n;faces.append((k,l,l+n,k+n))
 faces.extend([tuple(reversed(range(n))),tuple(range((len(rings)-1)*n,len(rings)*n))])
 mesh=bpy.data.meshes.new(name);mesh.from_pydata(vertices,[],faces);mesh.update();o=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(o);bpy.context.view_layer.objects.active=o;return finish(o,name,material,bone)

def curve(name,points,radius,material,bone='Head'):
 cu=bpy.data.curves.new(name,'CURVE');cu.dimensions='3D';cu.resolution_u=1;cu.bevel_depth=radius;cu.bevel_resolution=1
 spline=cu.splines.new('POLY');spline.points.add(len(points)-1)
 for p,co in zip(spline.points,points):p.co=(*co,1)
 o=bpy.data.objects.new(name,cu);bpy.context.collection.objects.link(o);bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.convert(target='MESH');o.select_set(False);return finish(o,name,material,bone)

def build_rig():
 bpy.ops.object.select_all(action='DESELECT');bpy.ops.object.armature_add();r=bpy.context.object;r.name='RunnerRig';bpy.ops.object.mode_set(mode='EDIT');r.data.edit_bones.remove(r.data.edit_bones[0])
 specs=[('Hips',(0,0,.88),(0,0,1.02),None),('Spine',(0,0,1.02),(0,0,1.43),'Hips'),('Head',(0,0,1.45),(0,0,1.94),'Spine')]
 for side,x in [('L',-.13),('R',.13)]:
  specs += [(f'Thigh{side}',(x,0,.91),(x,0,.52),'Hips'),(f'Shin{side}',(x,0,.52),(x,0,.16),f'Thigh{side}'),(f'Foot{side}',(x,0,.16),(x,-.18,.09),f'Shin{side}')]
 for side,sign in [('L',-1),('R',1)]:
  specs += [(f'Arm{side}',(sign*.245,0,1.39),(sign*.34,-.01,1.10),'Spine'),(f'Forearm{side}',(sign*.34,-.01,1.10),(sign*.35,-.07,.86),f'Arm{side}')]
 for name,h,t,parent in specs:
  b=r.data.edit_bones.new(name);b.head=h;b.tail=t
  if parent:b.parent=r.data.edit_bones[parent]
 bpy.ops.object.mode_set(mode='OBJECT');return r

def make_character(entry):
 global material_cache,parts,rig
 key,name,skinhex,shirt_hex,pants_hex,hair_style,outfit,bottom=entry
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 for a in list(bpy.data.actions):bpy.data.actions.remove(a)
 material_cache={};parts=[];random.seed(key)
 skin=mat('Skin',skinhex);shirt=mat('Jersey',shirt_hex);pants=mat('Trousers',pants_hex);hair=mat('Hair','292329');cream=mat('Cream','f2e6ca');eye=mat('Eye white','f8f3e7');iris=mat('Iris','3b2a24');black=mat('Pupil','171c22');lip=mat('Smile','764138')
 feminine=key in ['tara','nila','mira','sai'];rw=.23 if feminine else .25
 loft('Tailored jersey',[(.93,.18,.12),(1.02,.19,.13),(1.22,rw,.145),(1.36,rw,.13),(1.42,.19,.11)],shirt,'Spine')
 loft('Waist band',[(.86,.19,.125),(.96,.19,.125)],pants,'Hips')
 # Fitted cream side stripes and neckline remain visible at chase-camera distance.
 curve('Collar',[(-.13,-.075,1.42),(-.09,-.13,1.38),(0,-.15,1.355),(.09,-.13,1.38),(.13,-.075,1.42)],.012,cream,'Spine')
 if outfit=='jacket':
  bar('Jacket zip',(0,-.15,.98),(0,-.15,1.36),.009,.009,cream)
  for x in [-.115,.115]:bar('Pocket trim',(x,-.126,1.05),(x+.045,-.126,1.095),.008,.008,cream)
 if outfit=='sleeveless':
  ball('Hood',(0,.10,1.37),(.16,.10,.09),shirt,'Spine')
 bar('Neck',(0,0,1.4),(0,0,1.56),.085,.083,skin,'Head')
 ball('Face',(0,-.012,1.69),(.205,.18,.245),skin,'Head',16,12)
 ball('Chin',(0,-.05,1.53),(.125,.115,.085),skin)
 for x in [-.208,.208]:ball('Ear',(x,0,1.69),(.035,.03,.05),skin)
 ball('Nose',(0,-.184,1.665),(.028,.03,.037),skin)
 for x in [-.085,.085]:
  ball('Eye white',(x,-.178,1.724),(.05,.013,.031),eye)
  ball('Iris',(x,-.193,1.723),(.024,.008,.026),iris)
  ball('Pupil',(x,-.2,1.723),(.012,.005,.018),black)
  ball('Eye glint',(x-.008,-.205,1.736),(.007,.004,.009),eye,segments=8,rings=4)
  curve('Expressive brow',[(x-.05,-.18,1.79),(x,-.197,1.805),(x+.045,-.18,1.792)],.012,hair)
 curve('Smile',[(-.07,-.177,1.598),(-.035,-.191,1.578),(0,-.197,1.573),(.04,-.19,1.582),(.075,-.174,1.609)],.008,lip)
 curve('Teeth',[(-.045,-.19,1.593),(0,-.198,1.586),(.043,-.189,1.595)],.007,eye)
 if key=='vamshi':
  curve('Stubble',[(-.09,-.135,1.56),(-.06,-.15,1.525),(0,-.16,1.512),(.06,-.15,1.525),(.09,-.135,1.56)],.008,hair)
 # Hair: sculpted clusters provide distinct readable silhouettes.
 ball('Hair cap',(0,.025,1.86),(.211,.164,.13),hair)
 if hair_style in ['curls','curly_pony','bun','bob']:
  for i in range(18 if hair_style!='bob' else 24):
   a=i*2.39996;r=.16 if hair_style!='bob' else .205
   z=1.88+random.uniform(-.025,.075) if hair_style!='bob' else 1.64+random.random()*.29
   ball('Curl',(r*math.cos(a),.02+r*.7*math.sin(a),z),(.065,.055,.06),hair,segments=8,rings=6)
 if hair_style=='bun':
  ball('Braided bun',(0,.065,2.035),(.115,.105,.115),hair)
  for i in range(8):
   a=i*math.tau/8;ball('Braid',(math.cos(a)*.095,.06+math.sin(a)*.085,2.04),(.035,.032,.045),hair,segments=8,rings=6)
 if hair_style in ['pony','curly_pony']:
  ball('Hair tie',(0,.17,1.89),(.065,.03,.06),shirt)
  for i in range(5):ball('Ponytail',(math.sin(i*.7)*.035,.23+i*.025,1.88-i*.055),(.07,.065,.08),hair)
 if hair_style in ['side','quiff','waves_band']:
  for i in range(6):
   o=ball('Swept lock',(-.14+i*.055,-.055,1.925+(.035 if hair_style=='quiff' else 0)+math.sin(i)*.016),(.085,.125,.062),hair);o.rotation_euler.y=-.3
 if hair_style=='waves_band':
  band=mat('Headband',shirt_hex);curve('Headband',[(-.19,-.07,1.84),(-.12,-.14,1.854),(0,-.165,1.86),(.12,-.14,1.854),(.19,-.07,1.84)],.017,band)
 for side,sign in [('L',-1),('R',1)]:
  x=sign*.13
  # Separate thigh/shin geometry is weighted to the common shared rig.
  bar('Thigh',(x,0,.9),(x,0,.53),.105,.082,pants,f'Thigh{side}')
  ball('Knee',(x,0,.52),(.079,.075,.08),skin if bottom=='shorts' else pants,f'Shin{side}')
  bar('Shin',(x,0,.52),(x,0,.16),.074,.05,skin if bottom=='shorts' else pants,f'Shin{side}')
  if bottom=='pants':
   bar('Thigh stripe',(x+sign*.095,0,.82),(x+sign*.08,0,.56),.009,.008,cream,f'Thigh{side}')
   bar('Shin stripe',(x+sign*.073,0,.49),(x+sign*.055,0,.21),.008,.007,cream,f'Shin{side}')
  ball('Sneaker',(x,-.075,.105),(.092,.19,.085),shirt,f'Foot{side}')
  ball('Sneaker toe',(x,-.18,.09),(.087,.085,.062),cream,f'Foot{side}')
  ball('Sole',(x,-.08,.045),(.097,.196,.028),cream,f'Foot{side}')
  for yy in [-.04,-.08,-.12]:bar('Lace',(x-.04,yy,.175),(x+.04,yy,.175),.007,.007,eye,f'Foot{side}',8)
  shoulder=(sign*.245,0,1.39);elbow=(sign*.34,-.01,1.10);wrist=(sign*.35,-.07,.86)
  ball('Shoulder',shoulder,(.09,.09,.10),skin if outfit=='sleeveless' else shirt,f'Arm{side}')
  bar('Upper arm',shoulder,elbow,.079,.059,skin if outfit=='sleeveless' else shirt,f'Arm{side}')
  ball('Elbow',elbow,(.06,.061,.06),shirt if outfit=='jacket' else skin,f'Forearm{side}')
  bar('Forearm',elbow,wrist,.058,.04,shirt if outfit=='jacket' else skin,f'Forearm{side}')
  if outfit=='tee':bar('Sleeve cuff',(sign*.28,-.005,1.28),(sign*.29,-.005,1.25),.079,.076,cream,f'Arm{side}')
  ball('Hand',(sign*.35,-.08,.82),(.052,.05,.074),skin,f'Forearm{side}')
  ball('Thumb',(sign*.305,-.11,.834),(.026,.035,.042),skin,f'Forearm{side}')
 rig=build_rig()
 bpy.ops.object.select_all(action='DESELECT')
 for o in parts:o.select_set(True)
 bpy.context.view_layer.objects.active=parts[0];bpy.ops.object.join();mesh=bpy.context.object;mesh.name=name+'Mesh'
 mod=mesh.modifiers.new('Shared runner skeleton','ARMATURE');mod.object=rig;mesh.parent=rig
 rig.animation_data_create()
 for action_name in ['Idle','Run','Jump']:
  action=bpy.data.actions.new(action_name);rig.animation_data.action=action
  for frame in [1,7,13,19,25]:
   t=(frame-1)/24*math.tau
   for bone in rig.pose.bones:
    bone.rotation_mode='XYZ';bone.rotation_euler=(0,0,0);bone.location=(0,0,0)
   if action_name=='Run':
    for side,phase in [('L',t),('R',t+math.pi)]:
     rig.pose.bones['Thigh'+side].rotation_euler.x=math.cos(phase)*.95
     rig.pose.bones['Shin'+side].rotation_euler.x=max(0,math.sin(phase))*1.2+.15
     rig.pose.bones['Arm'+side].rotation_euler.x=-math.cos(phase)*.85
     rig.pose.bones['Forearm'+side].rotation_euler.x=-1.0
    rig.pose.bones['Spine'].rotation_euler.x=.19
    rig.pose.bones['Hips'].location.y=abs(math.sin(t))*.055
   elif action_name=='Idle':
    rig.pose.bones['Spine'].rotation_euler.x=math.sin(t)*.015
    rig.pose.bones['ArmL'].rotation_euler.z=-.03;rig.pose.bones['ArmR'].rotation_euler.z=.03
   else:
    for side in ['L','R']:
     rig.pose.bones['Thigh'+side].rotation_euler.x=-.45
     rig.pose.bones['Shin'+side].rotation_euler.x=.8
     rig.pose.bones['Arm'+side].rotation_euler.x=-1.0
     rig.pose.bones['Forearm'+side].rotation_euler.x=-.4
   for bone in rig.pose.bones:
    bone.keyframe_insert('rotation_euler',frame=frame);bone.keyframe_insert('location',frame=frame)
  action.use_fake_user=True
 rig.animation_data.action=bpy.data.actions.get('Idle')
 bpy.context.scene.frame_start=1;bpy.context.scene.frame_end=25;bpy.context.scene.render.fps=30;bpy.context.scene.frame_set(1)
 bpy.ops.export_scene.gltf(filepath=str(OUT/(key+'.glb')),export_format='GLB',export_animations=True,export_animation_mode='ACTIONS',export_skins=True,export_yup=True,export_apply=False)
 tri=sum(len(p.vertices)-2 for p in mesh.data.polygons)
 return {'id':key,'name':name,'triangles':tri,'skin':skinhex,'shirt':shirt_hex,'trousers':pants_hex,'hair':hair_style,'outfit':outfit,'bottom':bottom,'gender':'female' if feminine else 'male'}

records=[make_character(entry) for entry in ROSTER]
(OUT/'manifest.json').write_text(json.dumps({'source':'Original Blender geometry authored for Passing Game; concept-roster visual reference from the owner-approved generated boards. No third-party meshes or textures.','generator':'tools/art/build_characters.py','animations':['Idle','Run','Jump'],'characters':records},indent=2))
print('CHARACTERS_EXPORTED',json.dumps(records))
