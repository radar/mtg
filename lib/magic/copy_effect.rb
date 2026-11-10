module Magic
  # Copies of spells and abilities. `put_copies_on_stack!` puts each copy on the stack as a
  # Stack::SpellCopy (rule 707.10); `resolve!` is the low-level "run the effect" that a
  # SpellCopy calls when it resolves. No card moves between zones.
  module CopyEffect
    def self.resolve!(receiver, targets: [])
      resolver = receiver.method(:resolve!)
      pool = { target: targets.first, targets: targets }
      args = pool.select do |key, _|
        resolver.parameters.include?([:keyreq, key]) || resolver.parameters.include?([:key, key])
      end
      resolver.call(**args)
    end

    # Every way of copying a spell goes through here so "whenever you cast or copy" triggers (Magecraft) see each copy.
    def self.notify_copied!(game, spell:, player:, copies: 1)
      copies.times { game.notify!(Events::SpellCopied.new(spell: spell, player: player)) }
    end

    # Puts `copies` copies of `receiver` on the stack (rule 707.10), above whatever is there now, each with `targets`.
    def self.put_copies_on_stack!(game, receiver:, targets:, controller:, copies: 1)
      copies.times do
        game.stack.add(Magic::Stack::SpellCopy.new(receiver: receiver, targets: targets, controller: controller))
      end
    end

    # Puts `copies` copies of `receiver` on the stack, offering the "may choose new
    # targets" choice when it had targets to begin with; otherwise (no
    # targets, or nothing to retarget onto) the copies go on with no targets.
    #
    # `spell` is the spell card being copied, when the receiver is a spell (it is the receiver itself for a card). It is
    # what `Events::SpellCopied` carries; pass it when the receiver is a stand-in object (Grapeshot's storm copies).
    def self.resolve_with_choice!(actor:, receiver:, targets:, copies: 1, spell: (receiver if receiver.is_a?(Magic::Card)))
      copies += actor.game.battlefield.static_abilities.of_type(Abilities::Static::CopyMultiplier).sum(&:additional_copies)

      notify_copied!(actor.game, spell: spell, player: actor.controller, copies: copies) if spell

      if targets.any?
        actor.game.add_choice(Magic::Choice::MayCopyTargets.new(actor: actor, receiver: receiver, original_targets: targets, copies: copies))
      else
        put_copies_on_stack!(actor.game, receiver: receiver, targets: [], controller: actor.controller, copies: copies)
      end
    end
  end
end
