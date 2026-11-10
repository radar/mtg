# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::TapCreaturesRevealToBattlefield do
  include_context "two player game"

  let(:text) do
    "Parsed Korvelder {1}{G}{G}\nLegendary Creature — Elf Warrior\n" \
      "{G}, {T}, Tap two untapped creatures you control: Reveal a card from your hand or the top card of your library. " \
      "If you reveal a creature card this way, put it onto the battlefield. Activate only during your turn.\n3/3\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedKorvelder)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:korvelder) { ResolvePermanent("Parsed Korvelder", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:cub) { ResolvePermanent("Grizzly Bears", owner: p1) }

  def activate(taps: [bears, cub])
    p1.add_mana(green: 1)
    p1.activate_ability(ability: korvelder.activated_abilities.first) do |a|
      a.pay_mana(green: 1)
      a.pay_multi_tap(taps)
    end
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "puts a revealed creature card onto the battlefield and taps the costs" do
    creature = Card("Raging Goblin", owner: p1)
    p1.hand.add(creature)
    activate
    game.stack.resolve!
    game.resolve_choice!(card: creature)
    game.settle!

    expect(p1.creatures.map(&:name)).to include("Raging Goblin")
    expect([korvelder, bears, cub]).to all(be_tapped)
  end

  it "leaves a revealed noncreature card where it is" do
    land = Card("Forest", owner: p1)
    p1.library.add(land, 0)
    activate
    game.stack.resolve!
    game.resolve_choice!(card: land)
    game.settle!

    expect(p1.library.first).to eq(land)
  end

  it "can only be activated during your turn" do
    go_to_main_phase_for!(p2)

    expect { activate }.to raise_error(Magic::IllegalAction)
    expect(bears).not_to be_tapped
  end
end
