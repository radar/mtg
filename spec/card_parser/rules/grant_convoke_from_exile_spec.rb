# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Noncreature spells you cast from exile have convoke.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Exile Convoker {1}{R}\nCreature — Lizard Wizard\nNoncreature spells you cast from exile have convoke.\n1/4\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedExileConvoker)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:convoker) { ResolvePermanent("Parsed Exile Convoker", owner: p1) }
  let(:shock) { Card("Shock", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "lets you tap a creature to pay for a noncreature spell cast from exile" do
    shock.exile!
    game.play_permissions.grant_until_end_of_turn(card: shock, player: p1)

    p1.cast(card: shock) { |a| a.convoke(convoker, pay: :red).targeting(p2) }
    game.stack.resolve!

    expect(convoker).to be_tapped
    expect(p2.life).to eq(18)
  end

  it "does not give convoke to a spell cast from hand" do
    p1.hand.add(shock)
    action = cast_action_as(:normal, card: shock, player: p1)

    expect { action.convoke(convoker, pay: :red) }.to raise_error(/does not have convoke/)
  end
end
