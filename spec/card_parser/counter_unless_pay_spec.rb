# frozen_string_literal: true

require "spec_helper"

RSpec.describe "counter target spell unless its controller pays" do
  include_context "two player game"

  before do
    unless Magic::Cards.const_defined?(:ParsedHush)
      source = Magic::CardGenerator.generate(
        Magic::CardParser.parse("Parsed Hush {U}\nInstant\nCounter target spell unless its controller pays {1}.\n")
      )
      TOPLEVEL_BINDING.eval(source)
    end
    go_to_main_phase_for!(p2)
    p2.add_mana(blue: 1)
    @sol_ring = Card("Sol Ring", owner: p2)
    @sol_ring_cast = p2.cast(card: @sol_ring) { _1.pay_mana(generic: { blue: 1 }) }
    p1.add_mana(blue: 1)
    p1.cast(card: Card("Parsed Hush", owner: p1)) do
      _1.pay_mana(blue: 1)
      _1.targeting(@sol_ring_cast)
    end
  end

  it "counters the spell at once if its controller cannot pay" do
    game.stack.resolve!

    expect(@sol_ring.zone).to be_graveyard
  end

  it "counters the spell if its controller declines to pay" do
    p2.add_mana(white: 1)
    game.stack.resolve!
    game.skip_choice!
    game.stack.resolve!

    expect(@sol_ring.zone).to be_graveyard
  end

  it "lets the spell resolve if its controller pays" do
    p2.add_mana(white: 1)
    game.stack.resolve!
    game.resolve_choice!
    game.stack.resolve!

    expect(@sol_ring.zone).to be_battlefield
  end
end
