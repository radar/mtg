# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Create a token, then put a counter on a creature you control" do
  include_context "two player game"

  let(:text) do
    "Parsed Cat Rally {1}{W}\nSorcery\nCreate a 2/1 white Cat Warrior creature token, then put a vigilance counter on a creature you control.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedCatRally)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:spell) { Card("Parsed Cat Rally", owner: p1).tap { p1.hand.add(_1) } }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "puts the counter on a creature the controller picks" do
    bears = ResolvePermanent("Grizzly Bears")
    ResolvePermanent("Grizzly Bears", owner: p2)
    cast_and_resolve(card: spell, player: p1)

    expect(p1.creatures.map(&:name)).to include("Cat Warrior")
    expect(game.choices.last.choices).to all(satisfy { _1.controller == p1 })
    game.resolve_choice!(target: bears)

    expect(bears.counters.map(&:class).map(&:name).join).to include("Vigilance")
  end

  it "puts the counter on the new token when it is the only creature" do
    cast_and_resolve(card: spell, player: p1)
    cat = p1.creatures.find { _1.name == "Cat Warrior" }

    expect(cat.counters.map(&:class).map(&:name).join).to include("Vigilance")
  end
end
