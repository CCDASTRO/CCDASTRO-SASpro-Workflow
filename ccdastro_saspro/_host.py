"""Seti Astro Suite Pro adapter using the documented ScriptContext API."""
from copy import deepcopy
from pathlib import Path
import numpy as np
from ._core import image_array

class Host:
    title='Seti Astro Suite Pro'
    native_commands={'stat_stretch','remove_green','abe','graxpert','background_neutral',
        'white_balance','remove_stars','cosmic_clarity','syqontools','rcastro','texture_clarity',
        'wavescale_hdr','clahe','convo','satchroma','curves','ghs','levels','sfcc','crop','srgc'}
    def __init__(self,ctx): self.api=ctx
    def read(self):
        a=self.api.get_image()
        if a is None: raise ValueError('Open an image first.')
        doc=self.api.active_document()
        return image_array(a),deepcopy(getattr(doc,'metadata',{}) or {})
    def publish(self,data,metadata,name='CCDASTRO result'):
        return self.api.open_new_document(image_array(data),metadata=deepcopy(metadata),name=name)
    def halo_copy(self, data, metadata):
        return self.publish(data, metadata, 'CCDASTRO Halo Blaster working copy')

    def save(self,data,metadata,path):
        from ._io import save_fits
        return save_fits(path,data,metadata)
    def native(self,data,metadata,parameters):
        command=parameters.get('command'); preset=parameters.get('preset',{})
        if command not in self.native_commands or not isinstance(preset,dict):
            raise ValueError('Choose a supported SASpro image-processing command with a JSON preset object.')
        copy_metadata = deepcopy(metadata)
        if command == 'srgc':
            from astropy.wcs import WCS
            for key in ('wcs_header', 'original_header', 'header'):
                header = metadata.get(key)
                if header is not None:
                    try:
                        if WCS(header).has_celestial:
                            copy_metadata['wcs_header'] = deepcopy(header)
                            break
                    except (ValueError, TypeError):
                        pass
            else:
                raise ValueError('Plate-solve the linear master in SASpro before running SRGC.')
        previous=self.api.active_subwindow()
        before={id(doc) for _,doc in self.api.list_image_views()}
        self.api.open_new_document(image_array(data),metadata=copy_metadata,name='CCDASTRO native working copy')
        try:
            doc=self.api.active_document()
            if doc is None or id(doc) in before: raise RuntimeError('SASpro did not activate a separate working copy.')
            status = self.api.run_command(command,preset,target_doc=doc)
            if status is False:
                raise RuntimeError(f'SASpro reported that {command} did not complete.')
            result=image_array(doc.image);meta=deepcopy(getattr(doc,'metadata',{}) or {})
            if command == 'srgc' and (result.shape != data.shape or np.array_equal(result, data)):
                raise RuntimeError('SRGC returned no usable correction. Check the survey coverage and SASpro log.')
            return result,meta
        finally:
            # Leave only our temporary working document open on an error if the host
            # cannot close it without a save prompt. Never close a pre-existing view.
            if previous is not None:
                mdi=getattr(self.api.app,'mdi',None)
                if mdi is not None and hasattr(mdi,'setActiveSubWindow'): mdi.setActiveSubWindow(previous)
    def log(self,message): self.api.log(message)
