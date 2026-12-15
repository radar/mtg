# frozen_string_literal: true

require "spec_helper"

# Gap 5 (docs/engine_gaps_plan.md): a pending Choice asked as Magic::Questions, so any agent answers any choice.
RSpec.describe "Choice questions (Choice::Asking)" do
  include_context "two player game"

  let(:first_legal) { Magic::Agents::FirstLegalAgent.new }

  def pending_choice = game.choices.first

  def answer_with(agent, choice = pending_choice)
    arguments = agent.resolve_choice(game, choice)
    arguments == :skip ? game.skip_choice! : game.resolve_choice!(**arguments)
    arguments
  end

  def questions_of(choice, answers = {})
    choice.questions(answers).to_h
  end

  context "scry (Temple of Mystery)" do
    let(:top_cards) { p1.library.first(2) }

    before do
      p1.library.add(Card("Forest"))
      p1.library.add(Card("Island"))
      game.add_choice(Magic::Choice::Scry.new(actor: ResolvePermanent("Temple of Mystery", owner: p1), amount: 2))
    end

    it "asks which cards go to the bottom, then the order of the rest" do
      bottom = questions_of(pending_choice)[:bottom]
      expect(bottom).to be_a(Magic::Questions::PickMany)
      expect([bottom.min, bottom.max]).to eq([0, 2])

      top = questions_of(pending_choice, bottom: [top_cards.first])[:top]
      expect(top).to be_a(Magic::Questions::Order)
      expect(top.options).to eq([top_cards.last])
    end

    it "is answered by FirstLegalAgent (nothing to the bottom, the order kept)" do
      expected = top_cards
      expect(answer_with(first_legal)).to eq(bottom: [], top: expected)
      expect(p1.library.first(2)).to eq(expected)
    end
  end

  context "choose a creature type (Patchwork Banner)" do
    before do
      ResolvePermanent("Llanowar Elves", owner: p1)
      game.add_choice(Magic::Cards::PatchworkBanner::CreatureTypeChoice.new(actor: ResolvePermanent("Patchwork Banner", owner: p1)))
    end

    it "offers every creature type, the chooser's own creatures' types first" do
      question = questions_of(pending_choice)[:creature_type]

      expect(question).to be_a(Magic::Questions::PickOne)
      expect(question.options.first(2)).to contain_exactly("Elf", "Druid")
      expect(question.options).to include("Dragon")
    end

    it "is answered by FirstLegalAgent with a type its creatures have" do
      banner = pending_choice.actor
      answer_with(first_legal)

      expect(%w[Elf Druid]).to include(banner.chosen_creature_type)
    end
  end

  context "a mode chosen on resolution (Aether Channeler)" do
    before do
      game.add_choice(Magic::Cards::AetherChanneler::ModeChoice.new(actor: ResolvePermanent("Aether Channeler", owner: p1)))
    end

    it "offers the choice's modes" do
      expect(questions_of(pending_choice)[:mode].options).to eq(%i[bird bounce draw])
    end

    it "is answered with the first mode" do
      expect { answer_with(first_legal) }.to change { p1.creatures.count }.by(1)
    end
  end

  context "a \"you may pay\" trigger (Chaos Spewer: pay {2} or blight 2)" do
    before { ResolvePermanent("Grizzly Bears", owner: p1) }

    let!(:spewer) { ResolvePermanent("Chaos Spewer", owner: p1) }

    it "asks whether to accept first" do
      expect(pending_choice.next_question({}).first).to eq(Magic::Choice::ACCEPT)
    end

    it "declines for FirstLegalAgent, which skips the choice" do
      expect(answer_with(first_legal)).to eq(:skip)
      expect(game.choices.first).to be_a(Magic::Choice::Blight)
    end

    it "pays the mana from the pool for an agent that accepts and answers :auto" do
      p1.add_mana(red: 1, green: 1)
      agent = Magic::Agents::ScriptedAgent.new(answers: [true])
      def agent.resolve_choice(game, choice) = Magic::Agent.instance_method(:resolve_choice).bind_call(self, game, choice)

      expect(answer_with(agent)).to eq(payment: { red: 1, green: 1 })
      expect(p1.mana_pool.values.sum).to eq(0)
    end
  end

  context "ward" do
    let(:creature) { ResolvePermanent("Grizzly Bears", owner: p2) }
    let(:choice) { Magic::Choice::Ward.new(actor: creature, payer: p1, generic: 2) }

    it "asks the payer to accept, then for the mana" do
      expect(choice.chooser).to eq(p1)
      expect(questions_of(choice, Magic::Choice::ACCEPT => true).keys).to eq([Magic::Choice::ACCEPT, :payment])
    end

    it "resolves (and so counters) rather than skipping when declined" do
      expect(choice.arguments_for(Magic::Choice::ACCEPT => false)).to eq({})
    end
  end

  context "discard (cleanup down to hand size)" do
    let(:choice) { Magic::Choice::Discard.new(player: p1, amount: 2) }

    before { 3.times { p1.hand.add(Card("Forest")) } }

    it "asks for between one and two cards from hand" do
      question = questions_of(choice)[:cards]

      expect([question.min, question.max]).to eq([1, 2])
      expect(question.options).to eq(p1.hand.cards.to_a)
    end

    it "asks for a single card when only one is discarded" do
      expect(questions_of(Magic::Choice::Discard.new(player: p1)).keys).to eq([:card])
    end
  end

  it "raises InvalidAnswer for an answer that doesn't fit" do
    game.add_choice(Magic::Cards::AetherChanneler::ModeChoice.new(actor: ResolvePermanent("Aether Channeler", owner: p1)))
    agent = Magic::Agents::FirstLegalAgent.new
    def agent.answer(_game, _question) = :nope

    expect { agent.resolve_choice(game, pending_choice) }.to raise_error(Magic::InvalidAnswer, /:mode/)
  end

  describe "GameRunner" do
    let(:game) { Magic::Game.new(enforce_priority: true) }

    before do
      p1.agent = first_legal
      p2.agent = first_legal
    end

    it "answers a scry, a creature type, a mode and a \"you may pay\" with FirstLegalAgent" do
      go_to_main_phase!
      p1.library.add(Card("Forest"))
      game.add_choice(Magic::Choice::Scry.new(actor: ResolvePermanent("Temple of Mystery", owner: p1)))
      game.add_choice(Magic::Cards::PatchworkBanner::CreatureTypeChoice.new(actor: ResolvePermanent("Patchwork Banner", owner: p1)))
      game.add_choice(Magic::Cards::AetherChanneler::ModeChoice.new(actor: ResolvePermanent("Aether Channeler", owner: p1)))
      ResolvePermanent("Chaos Spewer", owner: p1, settle: false)
      game.settle!

      answered = 0
      while game.choices.any? && answered < 10
        expect { Magic::GameRunner.new(game: game, max_actions: 1).call }.to raise_error(Magic::GameRunner::NotFinished)
        answered += 1
      end

      expect(game.choices).to be_empty
    end
  end
end
